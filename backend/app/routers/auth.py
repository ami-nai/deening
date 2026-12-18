from fastapi import APIRouter, Depends, status, HTTPException, Request
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import get_current_user, get_db
from app.core.security import decode_token
from app.core import rate_limit
from app.core.config import settings
from app.core.rate_limit import rate_limiter, client_ip
from app.schemas.auth import(
    RegisterRequest, RegisterResponse,
    LoginRequest, TokenResponse,
    RefreshRequest, RecoverRequest, ResetPasswordRequest,
)
from app.services.auth_service import(
    register_user, login_user, login_account_key,
    send_recovery_code, reset_password,
)
from app.models.user import User
from app.services.session_service import validate_session, token_ids, session_tokens, revoke_session

router = APIRouter(prefix="/auth", tags=["auth"])

@router.post("/register", response_model=RegisterResponse, status_code=201)
async def register(body: RegisterRequest, request: Request, db: AsyncSession=Depends(get_db)):
    rate_limiter.hit(f"register:ip:{client_ip(request)}", rate_limit.REGISTER_PER_IP)
    return await register_user(body, db)

@router.post("/login", response_model=TokenResponse)
async def login(body: LoginRequest, request: Request, db: AsyncSession = Depends(get_db)):
    ip = client_ip(request)
    rate_limiter.hit(f"login:ip:{ip}", rate_limit.LOGIN_PER_IP)
    account = await login_account_key(body.username, db)
    failures = [
        (f"login:fail:{account}:{ip}", rate_limit.LOGIN_FAILURES_PER_ACCOUNT_IP),
        (f"login:fail:{account}", rate_limit.LOGIN_FAILURES_PER_ACCOUNT),
    ]
    rate_limiter.check_all(failures)
    try:
        return await login_user(body, db)
    except HTTPException as error:
        if error.status_code == status.HTTP_401_UNAUTHORIZED:
            rate_limiter.record_all(failures)
        raise

@router.post("/refresh", response_model=TokenResponse)
async def refresh(body: RefreshRequest, db: AsyncSession = Depends(get_db)):
    payload = decode_token(body.refresh_token)
    if not payload or payload.get("type") != "refresh":
        raise HTTPException(
            status_code=401,
            detail="Invalid refresh token",
        )

    session_id = await validate_session(payload, db)
    user_id, _ = token_ids(payload)
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()

    if not user or not user.is_active:
        raise HTTPException(
            status_code=401,
            detail="Invalid refresh token",
        )

    return session_tokens(user, session_id)


@router.post("/logout", status_code=204)
async def logout(body: RefreshRequest, db: AsyncSession = Depends(get_db)):
    await revoke_session(body.refresh_token, db)


@router.post("/recover")
async def recover(body: RecoverRequest, request: Request, db: AsyncSession=Depends(get_db)):
    if not settings.email_enabled:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Password recovery by email isn't available yet.",
        )
    ip = client_ip(request)
    email = str(body.email).strip().lower()
    rate_limiter.hit_all([
        (f"recover:ip:{ip}", rate_limit.RECOVER_PER_IP),
        (f"recover:email:{email}:{ip}", rate_limit.RECOVER_PER_EMAIL_IP),
        (f"recover:email:{email}", rate_limit.RECOVER_PER_EMAIL),
    ])
    await send_recovery_code(body.email, db)
    return {"message": "If this email is registered, a code has been sent"}

@router.post("/reset", status_code=200)
async def reset(body: ResetPasswordRequest, request: Request, db: AsyncSession=Depends(get_db)):
    ip = client_ip(request)
    rate_limiter.hit(f"reset:ip:{ip}", rate_limit.RESET_PER_IP)
    email = str(body.email).strip().lower()
    failures = [
        (f"reset:fail:{email}:{ip}", rate_limit.RESET_FAILURES_PER_EMAIL_IP),
        (f"reset:fail:{email}", rate_limit.RESET_FAILURES_PER_EMAIL),
    ]
    rate_limiter.check_all(failures)
    try:
        await reset_password(body.email, body.code, body.new_password, db)
    except HTTPException as error:
        if error.status_code == status.HTTP_400_BAD_REQUEST:
            rate_limiter.record_all(failures)
        raise
    return {"message": "Password reset successful"}

@router.get("/me")
async def me(current_user: User = Depends(get_current_user)):
    return {
        "id": str(current_user.id),
        "username": current_user.username,
        "has_recovery_email": current_user.email is not None,
        "has_location": current_user.latitude is not None
        and current_user.longitude is not None,
        "setup_complete": current_user.setup_completed_at is not None,
    }
