from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import get_current_user, get_db
from app.models.user import User
from app.schemas.prayer import (
    MonthDetailResponse,
    MonthResponseItem,
    PrayerActionRequest,
    PrayerLogRequest,
    PrayerLogResponse,
    PrayerStatusResponse,
)
from app.services.prayer_service import (
    PrayerLogError,
    get_month,
    get_month_detail,
    get_status,
    log_prayer,
    unlog_prayer,
)

router = APIRouter(prefix="/prayers", tags=["prayers"])


@router.post("/log", response_model=PrayerLogResponse, status_code=201)
async def log(
    body: PrayerLogRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    try:
        log_row, created = await log_prayer(
            current_user, body.date, body.prayer, db, kaza=body.kaza
        )
    except PrayerLogError as error:
        raise HTTPException(status_code=400, detail=str(error)) from error
    return PrayerLogResponse.from_model(log_row, created=created)


@router.post("/unlog", status_code=204)
async def unlog(
    body: PrayerActionRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    try:
        await unlog_prayer(current_user, body.date, body.prayer, db)
    except PrayerLogError as error:
        raise HTTPException(status_code=400, detail=str(error)) from error


@router.get("/month", response_model=list[MonthResponseItem])
async def month(
    month: str = Query(..., pattern=r"^\d{4}-\d{2}$"),
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    return await get_month(current_user, month, db)


@router.get("/month/detail", response_model=MonthDetailResponse)
async def month_detail(
    month: str = Query(..., pattern=r"^\d{4}-\d{2}$"),
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    return await get_month_detail(current_user, month, db)


@router.get("/status", response_model=PrayerStatusResponse)
async def status(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    return await get_status(current_user, db)