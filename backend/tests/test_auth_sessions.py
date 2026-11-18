import unittest
from datetime import datetime, timedelta, timezone
from uuid import uuid4

from fastapi import HTTPException
from httpx import ASGITransport, AsyncClient
from app.main import app
from app.core.dependencies import get_db
from sqlalchemy import create_engine, select
from sqlalchemy.orm import Session

from app.core.database import Base
from app.core.security import decode_token, hash_password
from app.models.user import User
from app.models.prayer_log import PrayerLog
from app.models.user_stats import UserStats
from app.models.auth_session import AuthSession
from app.services.session_service import issue_session, revoke_session, validate_session


class AsyncDatabase:
    def __init__(self, session):
        self.session = session

    def add(self, row):
        self.session.add(row)

    async def execute(self, statement):
        return self.session.execute(statement)

    async def commit(self):
        self.session.commit()


class SessionTests(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.engine = create_engine('sqlite://')
        Base.metadata.create_all(self.engine)
        self.session = Session(self.engine, expire_on_commit=False)
        self.db = AsyncDatabase(self.session)
        self.user = User(id=uuid4(), username='session-test', password_hash='unused')
        self.session.add(self.user)
        self.session.commit()

    def tearDown(self):
        self.session.close()
        self.engine.dispose()

    async def test_logout_revokes_access_and_refresh_only_for_current_login(self):
        first = await issue_session(self.user, self.db)
        second = await issue_session(self.user, self.db)
        for token in (first['access_token'], first['refresh_token']):
            await validate_session(decode_token(token), self.db)
        await revoke_session(first['refresh_token'], self.db)
        await revoke_session(first['refresh_token'], self.db)
        for token in (first['access_token'], first['refresh_token']):
            with self.assertRaises(HTTPException) as error:
                await validate_session(decode_token(token), self.db)
            self.assertEqual(error.exception.status_code, 401)
        await validate_session(decode_token(second['access_token']), self.db)
        await validate_session(decode_token(second['refresh_token']), self.db)

    async def test_legacy_malformed_expired_and_wrong_user_sessions_rejected(self):
        tokens = await issue_session(self.user, self.db)
        payload = decode_token(tokens['access_token'])
        for invalid in ({'sub': str(self.user.id)}, {'sub': 'bad', 'sid': 'bad'},
                        {**payload, 'sub': str(uuid4())}):
            with self.assertRaises(HTTPException):
                await validate_session(invalid, self.db)
        session = self.session.execute(select(AuthSession)).scalar_one()
        session.expires_at = datetime.now(timezone.utc) - timedelta(seconds=1)
        self.session.commit()
        with self.assertRaises(HTTPException):
            await validate_session(payload, self.db)

    async def test_access_or_invalid_token_cannot_revoke_session(self):
        tokens = await issue_session(self.user, self.db)
        await revoke_session('invalid', self.db)
        await revoke_session(tokens['access_token'], self.db)
        await validate_session(decode_token(tokens['access_token']), self.db)

    async def test_http_logout_rejects_old_tokens(self):
        tokens = await issue_session(self.user, self.db)
        async def database_override():
            yield self.db
        app.dependency_overrides[get_db] = database_override
        try:
            async with AsyncClient(transport=ASGITransport(app=app), base_url='http://test') as client:
                headers = {'Authorization': 'Bearer ' + tokens['access_token']}
                self.assertEqual((await client.get('/api/v1/auth/me', headers=headers)).status_code, 200)
                body = {'refresh_token': tokens['refresh_token']}
                self.assertEqual((await client.post('/api/v1/auth/logout', json=body)).status_code, 204)
                self.assertEqual((await client.post('/api/v1/auth/logout', json=body)).status_code, 204)
                self.assertEqual((await client.get('/api/v1/auth/me', headers=headers)).status_code, 401)
                self.assertEqual((await client.post('/api/v1/auth/refresh', json=body)).status_code, 401)
        finally:
            app.dependency_overrides.clear()

    async def test_login_accepts_username_or_normalized_email(self):
        self.user.username = 'TestUser'
        self.user.email = 'person@example.com'
        self.user.password_hash = hash_password('correct-password')
        self.session.commit()
        async def database_override():
            yield self.db
        app.dependency_overrides[get_db] = database_override
        try:
            async with AsyncClient(transport=ASGITransport(app=app), base_url='http://test') as client:
                for identifier in ['TestUser', ' TestUser ', 'person@example.com', ' PERSON@EXAMPLE.COM ']:
                    response = await client.post('/api/v1/auth/login', json={
                        'username': identifier, 'password': 'correct-password',
                    })
                    self.assertEqual(response.status_code, 200, response.text)
                    self.assertEqual(response.json()['username'], 'TestUser')
                    self.assertIn('sid', decode_token(response.json()['access_token']))
                for identifier, password in [('person@example.com', 'wrong'),
                                             ('missing@example.com', 'correct-password'),
                                             ('testuser', 'correct-password')]:
                    response = await client.post('/api/v1/auth/login', json={
                        'username': identifier, 'password': password,
                    })
                    self.assertEqual(response.status_code, 401)
                    self.assertEqual(response.json()['detail'], 'Invalid username, email, or password')
                self.user.is_active = False
                self.session.commit()
                response = await client.post('/api/v1/auth/login', json={
                    'username': 'person@example.com', 'password': 'correct-password',
                })
                self.assertEqual(response.status_code, 403)
        finally:
            app.dependency_overrides.clear()
