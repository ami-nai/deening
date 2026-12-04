import unittest
from datetime import datetime, timedelta, timezone
from unittest.mock import AsyncMock, patch
from uuid import uuid4

from fastapi import HTTPException
from httpx import ASGITransport, AsyncClient
from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.core.database import Base
from app.core.dependencies import get_db
from app.core.rate_limit import Limit, RateLimiter, rate_limiter
from app.core.security import hash_password
from app.main import app
from app.models.user import User
from tests.test_auth_sessions import AsyncDatabase


class FakeClock:
    def __init__(self):
        self.now = 1000.0

    def __call__(self):
        return self.now


class RateLimiterTests(unittest.TestCase):
    def test_blocks_after_limit_until_window_passes(self):
        clock = FakeClock()
        limiter = RateLimiter(clock=clock)
        limit = Limit(2, 60)
        limiter.hit('k', limit)
        limiter.hit('k', limit)
        with self.assertRaises(HTTPException) as error:
            limiter.hit('k', limit)
        self.assertEqual(error.exception.status_code, 429)
        self.assertEqual(error.exception.headers['Retry-After'], '60')
        limiter.hit('other', limit)  # keys are independent
        clock.now += 60
        limiter.hit('k', limit)

    def test_check_does_not_count(self):
        limiter = RateLimiter(clock=FakeClock())
        for _ in range(5):
            limiter.check('k', Limit(1, 60))

    def test_sweep_drops_expired_keys(self):
        clock = FakeClock()
        limiter = RateLimiter(clock=clock)
        limiter.hit('old', Limit(5, 10))
        clock.now += 11
        limiter._sweep()
        self.assertNotIn('old', limiter._hits)


class AuthRateLimitTests(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        rate_limiter.reset()
        self.engine = create_engine('sqlite://')
        Base.metadata.create_all(self.engine)
        self.session = Session(self.engine, expire_on_commit=False)
        self.db = AsyncDatabase(self.session)
        self.user = User(id=uuid4(), username='limited', email='limited@example.com',
                         password_hash=hash_password('correct-password'))
        self.session.add(self.user)
        self.session.commit()

        async def database_override():
            yield self.db
        app.dependency_overrides[get_db] = database_override

    def tearDown(self):
        app.dependency_overrides.clear()
        rate_limiter.reset()
        self.session.close()
        self.engine.dispose()

    def client(self):
        return AsyncClient(transport=ASGITransport(app=app), base_url='http://test')

    async def test_failed_logins_lock_the_account_but_not_others(self):
        async with self.client() as client:
            for _ in range(10):
                response = await client.post('/api/v1/auth/login', json={
                    'username': 'LIMITED', 'password': 'wrong'})
                self.assertEqual(response.status_code, 401)
            # Correct password is refused too while the account is locked.
            response = await client.post('/api/v1/auth/login', json={
                'username': 'limited', 'password': 'correct-password'})
            self.assertEqual(response.status_code, 429)
            self.assertIn('Retry-After', response.headers)
            response = await client.post('/api/v1/auth/login', json={
                'username': 'someone_else', 'password': 'wrong'})
            self.assertEqual(response.status_code, 401)

    async def test_successful_logins_do_not_count_against_the_account(self):
        async with self.client() as client:
            for _ in range(12):
                response = await client.post('/api/v1/auth/login', json={
                    'username': 'limited', 'password': 'correct-password'})
                self.assertEqual(response.status_code, 200)

    async def test_wrong_recovery_codes_are_limited(self):
        self.user.recovery_code = '123456'
        self.user.recovery_code_expires_at = datetime.now(timezone.utc) + timedelta(minutes=5)
        self.session.commit()
        body = {'email': 'limited@example.com', 'new_password': 'new-password'}
        async with self.client() as client:
            for guess in range(5):
                response = await client.post('/api/v1/auth/reset', json={**body, 'code': f'00000{guess}'})
                self.assertEqual(response.status_code, 400)
            response = await client.post('/api/v1/auth/reset', json={**body, 'code': '123456'})
            self.assertEqual(response.status_code, 429)

    async def test_recovery_emails_are_limited_per_address(self):
        with patch('app.services.auth_service.send_recovery_email', new_callable=AsyncMock) as send:
            async with self.client() as client:
                for _ in range(3):
                    response = await client.post('/api/v1/auth/recover', json={'email': 'limited@example.com'})
                    self.assertEqual(response.status_code, 200)
                response = await client.post('/api/v1/auth/recover', json={'email': 'LIMITED@example.com'})
                self.assertEqual(response.status_code, 429)
        self.assertEqual(send.await_count, 3)
