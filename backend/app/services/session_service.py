from datetime import datetime, timedelta, timezone
from uuid import UUID, uuid4

from fastapi import HTTPException
from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.security import create_access_token, create_refresh_token, decode_token
from app.models.auth_session import AuthSession
from app.models.user import User


async def issue_session(user: User, db: AsyncSession) -> dict:
    session_id = uuid4()
    db.add(AuthSession(
        id=session_id, user_id=user.id,
        expires_at=datetime.now(timezone.utc) + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS),
    ))
    await db.commit()
    return session_tokens(user, session_id)


def session_tokens(user: User, session_id: UUID) -> dict:
    return {
        'username': user.username,
        'access_token': create_access_token(str(user.id), str(session_id)),
        'refresh_token': create_refresh_token(str(user.id), str(session_id)),
    }


def token_ids(payload: dict) -> tuple[UUID, UUID]:
    try:
        return UUID(payload['sub']), UUID(payload['sid'])
    except (KeyError, ValueError, TypeError, AttributeError):
        raise HTTPException(status_code=401, detail='Invalid or expired session')


async def validate_session(payload: dict, db: AsyncSession) -> UUID:
    user_id, session_id = token_ids(payload)
    result = await db.execute(select(AuthSession.id).where(
        AuthSession.id == session_id,
        AuthSession.user_id == user_id,
        AuthSession.revoked_at.is_(None),
        AuthSession.expires_at > datetime.now(timezone.utc),
    ))
    if result.scalar_one_or_none() is None:
        raise HTTPException(status_code=401, detail='Invalid or expired session')
    return session_id


async def revoke_session(refresh_token: str, db: AsyncSession) -> None:
    # Idempotent, including expired/legacy tokens that cannot be used again.
    payload = decode_token(refresh_token)
    if payload.get('type') != 'refresh':
        return
    try:
        user_id, session_id = token_ids(payload)
    except HTTPException:
        return
    await db.execute(update(AuthSession).where(
        AuthSession.id == session_id,
        AuthSession.user_id == user_id,
        AuthSession.revoked_at.is_(None),
    ).values(revoked_at=datetime.now(timezone.utc)))
    await db.commit()
