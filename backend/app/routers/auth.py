from fastapi import APIRouter, Depends, status, HTTPException
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import get_current_user, get_db
from app.core.security import decode_token
from app.schemas.auth import(
    RegisterRequest, RegisterResponse,
    LoginRequest, TokenResponse,
    RefreshRequest, RecoverRequest, ResetPasswordRequest,
)
from app.services.auth_service import(
    register_user, login_user,
    send_recovery_code, reset_password,
)
from app.models.user import User
from app.services.session_service import validate_session, token_ids, session_tokens, revoke_session

router = APIRouter(prefix="/auth", tags=["auth"])

@router.post("/register", response_model=RegisterResponse, status_code=201)
async def register(body: RegisterRequest, db: AsyncSession=Depends(get_db)):
    return await register_user(body, db)

@router.post("/login", response_model=TokenResponse)
async def login(body: LoginRequest, db: AsyncSession = Depends(get_db)):
    return await login_user(body, db)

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


@router.post("/recover") # Why TokenResponse is needed here as it's not sending tokenResponse. Or there is anything else needs to be understand 
async def recover(body: RecoverRequest, db: AsyncSession=Depends(get_db)):
    result = await send_recovery_code(body.email, db)
    return {"message": "If this email is registered, a code has been sent"}

@router.post("/reset", status_code=200)
async def reset(body: ResetPasswordRequest, db: AsyncSession=Depends(get_db)):
    await reset_password(body.email, body.code, body.new_password, db)
    return {"message": "Password reset successful"}

@router.get("/me")
async def me(current_user: User = Depends(get_current_user)):
    return {
        "id": str(current_user.id),
        "username": current_user.username,
        "has_recovery_email": current_user.email is not None,
        "has_location": current_user.latitude is not None
        and current_user.longitude is not None,
    }
