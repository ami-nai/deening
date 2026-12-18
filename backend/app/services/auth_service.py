from fastapi import HTTPException, status
from datetime import datetime, timedelta, timezone
from sqlalchemy import select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import(
    hash_password, verify_password, generate_recovery_code, codes_match,
)
from app.core.email import send_recovery_email
from app.core.config import settings
from app.schemas.auth import RegisterRequest, LoginRequest
from app.models.user import User
from app.models.auth_session import AuthSession
from app.services.session_service import issue_session

async def register_user(body: RegisterRequest, db: AsyncSession) -> dict:
    
    user = User(
        username=body.username,
        password_hash=hash_password(body.password),
        email=body.email,
    )

    db.add(user)

    
    try:
        await db.commit()
    except IntegrityError as e:
        await db.rollback()

        error_msg = str(e.orig).lower()
        if "username" in error_msg:
            detail = "Username already taken"
        elif "email" in error_msg:
            detail = "Email already in use"
        else:
            detail = "Something went wrong" #User registration failed due to a conflict
        
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=detail,
        )
    await db.refresh(user)
    
    return await issue_session(user, db)

def _login_name(identifier: str) -> str:
    # Registration forbids @ in usernames, so the two namespaces are unambiguous.
    identifier = identifier.strip()
    return identifier.lower() if '@' in identifier else identifier


async def _find_login_user(identifier: str, db: AsyncSession) -> User | None:
    name = _login_name(identifier)
    lookup = (User.email == name) if '@' in name else (User.username == name)
    result = await db.execute(select(User).where(lookup))
    return result.scalar_one_or_none()


async def login_account_key(identifier: str, db: AsyncSession) -> str:
    """The account a login names, for rate limiting: its id when it exists,
    so an account's username and email share one count; otherwise the name
    as it would be looked up."""
    user = await _find_login_user(identifier, db)
    return f"user:{user.id}" if user else f"name:{_login_name(identifier)}"


async def login_user(body: LoginRequest, db: AsyncSession) -> dict:
    user = await _find_login_user(body.username, db)

    if not user or not verify_password(body.password, user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid username, email, or password",
        )
    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Account is inactive",
        )
    
    return await issue_session(user, db)

async def send_recovery_code(email: str, db: AsyncSession) -> None:
    result = await db.execute(select(User).where(User.email == email.strip().lower()))
    user = result.scalar_one_or_none()

    #Always retun success - never reveal if email exists
    if not user:
        return
    
    # Resend a code that is still valid rather than replace it, so someone
    # requesting codes for this address can't cancel the one its owner has.
    now = datetime.now(timezone.utc)
    expires = user.recovery_code_expires_at
    if expires is not None and expires.tzinfo is None:
        expires = expires.replace(tzinfo=timezone.utc)
    if user.recovery_code and expires is not None and expires > now:
        code = user.recovery_code
    else:
        code = generate_recovery_code()
        user.recovery_code = code
        user.recovery_code_expires_at = now + timedelta(
            minutes=settings.RECOVERY_CODE_EXPIRE_MINUTES
        )
        await db.commit()
    await send_recovery_email(email, code)

async def reset_password(email: str, code: str, new_password: str, db: AsyncSession):
    result = await db.execute(select(User).where(User.email == email.strip().lower()))
    user = result.scalar_one_or_none()

    if not user or not user.recovery_code or not user.recovery_code_expires_at:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid or expired code",
        )
    
    if not codes_match(user.recovery_code, code):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid or expired code",
        )
    
    if datetime.now(timezone.utc) > user.recovery_code_expires_at:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid or expired code",
        )
    
    await db.execute(update(AuthSession).where(AuthSession.user_id == user.id).values(
        revoked_at=datetime.now(timezone.utc)
    ))
    user.password_hash = hash_password(new_password)
    user.recovery_code = None
    user.recovery_code_expires_at = None

    await db.commit()