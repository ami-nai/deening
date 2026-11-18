from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import get_current_user, get_db
from app.models.user import User
from app.schemas.user import LocationUpdateRequest

router = APIRouter(prefix="/users", tags=["users"])


@router.put("/location", status_code=204)
async def update_location(
    body: LocationUpdateRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    current_user.latitude = body.latitude
    current_user.longitude = body.longitude
    if body.timezone:
        current_user.timezone = body.timezone
    await db.commit()
