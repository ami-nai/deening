import unittest
from datetime import datetime, timedelta, timezone
from unittest.mock import AsyncMock, patch
from uuid import uuid4

from fastapi import HTTPException
from httpx import ASGITransport, AsyncClient
from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.core.config import settings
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
        for name, value in (('RESEND_API_KEY', 'test-key'), ('EMAIL_FROM', 'Deening <mail@example.com>')):
            patcher = patch.object(settings, name, value)
            patcher.start()
            self.addCleanup(patcher.stop)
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

    def client(self, ip='10.0.0.1'):
        return AsyncClient(transport=ASGITransport(app=app, client=(ip, 1234)),
                           base_url='http://test')

    async def login(self, ip, username='limited', password='wrong'):
        async with self.client(ip) as client:
            return await client.post('/api/v1/auth/login', json={
                'username': username, 'password': password})

    async def test_failed_logins_lock_that_address_out_of_the_account(self):
        for _ in range(10):
            self.assertEqual((await self.login('10.0.0.1')).status_code, 401)
        # The correct password is refused too, from that address.
        response = await self.login('10.0.0.1', password='correct-password')
        self.assertEqual(response.status_code, 429)
        self.assertIn('Retry-After', response.headers)
        # Other accounts are unaffected.
        self.assertEqual((await self.login('10.0.0.1', 'someone_else')).status_code, 401)

    async def test_an_attacker_cannot_lock_the_owner_out(self):
        for _ in range(10):
            await self.login('10.0.0.66')
        response = await self.login('10.0.0.1', password='correct-password')
        self.assertEqual(response.status_code, 200)

    async def test_guessing_from_many_addresses_is_capped(self):
        for attacker in range(5):
            for _ in range(10):
                await self.login(f'10.0.1.{attacker}')
        response = await self.login('10.0.0.1', password='correct-password')
        self.assertEqual(response.status_code, 429)

    async def test_username_and_email_share_the_accounts_count(self):
        for _ in range(5):
            await self.login('10.0.0.1', 'limited')
            await self.login('10.0.0.1', 'LIMITED@example.com')
        response = await self.login('10.0.0.1', password='correct-password')
        self.assertEqual(response.status_code, 429)

    async def test_usernames_differing_in_case_are_counted_apart(self):
        # Usernames are case-sensitive, so "LIMITED" is not this account.
        for _ in range(10):
            await self.login('10.0.0.1', 'LIMITED')
        response = await self.login('10.0.0.1', password='correct-password')
        self.assertEqual(response.status_code, 200)

    async def test_successful_logins_do_not_count_against_the_account(self):
        async with self.client() as client:
            for _ in range(12):
                response = await client.post('/api/v1/auth/login', json={
                    'username': 'limited', 'password': 'correct-password'})
                self.assertEqual(response.status_code, 200)

    async def reset(self, ip, code):
        async with self.client(ip) as client:
            return await client.post('/api/v1/auth/reset', json={
                'email': 'limited@example.com', 'new_password': 'new-password', 'code': code})

    async def recover(self, ip, email='limited@example.com'):
        async with self.client(ip) as client:
            return await client.post('/api/v1/auth/recover', json={'email': email})

    async def test_recovery_without_email_setup_says_it_is_unavailable(self):
        with patch.object(settings, 'EMAIL_FROM', None), \
                patch('app.services.auth_service.send_recovery_email', new_callable=AsyncMock) as send:
            response = await self.recover('10.0.0.70')
        self.assertEqual(response.status_code, 503)
        self.assertIn('isn\'t available', response.json()['detail'])
        send.assert_not_awaited()

    def give_code(self):
        self.user.recovery_code = '123456'
        self.user.recovery_code_expires_at = datetime.now(timezone.utc) + timedelta(minutes=5)
        self.session.commit()

    async def test_wrong_recovery_codes_lock_that_address(self):
        self.give_code()
        for guess in range(5):
            self.assertEqual((await self.reset('10.0.0.66', f'00000{guess}')).status_code, 400)
        self.assertEqual((await self.reset('10.0.0.66', '123456')).status_code, 429)
        # The owner, elsewhere, can still use the code.
        self.assertEqual((await self.reset('10.0.0.1', '123456')).status_code, 200)

    async def test_wrong_recovery_codes_are_capped_across_addresses(self):
        self.give_code()
        for attacker in range(2):
            for guess in range(5):
                await self.reset(f'10.0.1.{attacker}', f'00000{guess}')
        self.assertEqual((await self.reset('10.0.0.1', '123456')).status_code, 429)

    async def test_recovery_emails_are_limited_per_address(self):
        with patch('app.services.auth_service.send_recovery_email', new_callable=AsyncMock) as send:
            for _ in range(3):
                self.assertEqual((await self.recover('10.0.0.66')).status_code, 200)
            self.assertEqual((await self.recover('10.0.0.66', 'LIMITED@example.com')).status_code, 429)
            # Someone else's requests don't stop the owner asking.
            self.assertEqual((await self.recover('10.0.0.1')).status_code, 200)
        self.assertEqual(send.await_count, 4)

    async def test_recovery_emails_are_capped_across_addresses(self):
        with patch('app.services.auth_service.send_recovery_email', new_callable=AsyncMock):
            for attacker in range(4):
                for _ in range(3):
                    await self.recover(f'10.0.1.{attacker}')
            self.assertEqual((await self.recover('10.0.0.1')).status_code, 429)

    async def test_a_new_request_resends_a_code_still_valid(self):
        with patch('app.services.auth_service.send_recovery_email', new_callable=AsyncMock) as send:
            await self.recover('10.0.0.1')
            await self.recover('10.0.0.66')
        first, second = (call.args[1] for call in send.await_args_list)
        self.assertEqual(first, second)
        self.assertEqual((await self.reset('10.0.0.1', first)).status_code, 200)
