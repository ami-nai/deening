from datetime import datetime, timezone
from zoneinfo import ZoneInfo

import httpx
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import ValidationError

from app.core.config import settings
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import get_current_user, get_db
from app.models.user import User
from app.schemas.user import CalculationRequest, LocationUpdateRequest, LocationResponse, SetupRequest
from app.services.prayer_times import (calculation_for, get_prayer_times, regional_calculation,
                                       METHODS, MADHABS)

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


@router.get("/location", response_model=LocationResponse)
async def get_location(current_user: User = Depends(get_current_user)):
    calculation = calculation_for(current_user)
    region = regional_calculation(current_user.timezone)
    return LocationResponse(latitude=current_user.latitude,
                            longitude=current_user.longitude,
                            timezone=current_user.timezone,
                            prayer_times=_todays_prayer_times(current_user),
                            method=calculation.method,
                            madhab=calculation.madhab,
                            method_is_auto=getattr(current_user, "calc_method", None) not in METHODS,
                            madhab_is_auto=getattr(current_user, "madhab", None) not in MADHABS,
                            region_method=region.method,
                            region_madhab=region.madhab,
                            setup_complete=is_setup_complete(current_user))


@router.put("/calculation", status_code=204)
async def update_calculation(
    body: CalculationRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    current_user.calc_method = body.method
    current_user.madhab = body.madhab
    await db.commit()


@router.post("/setup", status_code=204)
async def complete_setup(
    body: SetupRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Saves the method and Asr chosen in first-run setup and marks it done.
    The location is saved first, through PUT /location."""
    if current_user.latitude is None or current_user.longitude is None:
        raise HTTPException(status_code=400, detail="Set your location first.")
    current_user.calc_method = body.method
    current_user.madhab = body.madhab
    if current_user.setup_completed_at is None:
        current_user.setup_completed_at = datetime.now(timezone.utc)
    await db.commit()


def is_setup_complete(user: User) -> bool:
    return getattr(user, "setup_completed_at", None) is not None


def _todays_prayer_times(user: User, now: datetime | None = None) -> dict[str, str] | None:
    if user.latitude is None or user.longitude is None:
        return None
    try:
        tz = user.timezone
        today = (now or datetime.now(timezone.utc)).astimezone(ZoneInfo(tz)).date()
        times = get_prayer_times(user.latitude, user.longitude, today, tz, calculation_for(user))
        return {prayer: start.strftime("%H:%M") for prayer, start in times.items()}
    except Exception:
        # Polar day or night, or a bad timezone: show no times rather than fail.
        return None


@router.get("/locations/search")
async def search_locations(
    q: str = Query(min_length=3, max_length=100),
    current_user: User = Depends(get_current_user),
):
    params = {"name": q.strip(), "count": 10, "language": "en"}
    if len(params["name"]) < 3:
        raise HTTPException(422, "Enter at least three characters")
    if settings.GEOCODING_API_KEY:
        params["apikey"] = settings.GEOCODING_API_KEY
    try:
        async with httpx.AsyncClient(timeout=8.0) as client:
            response = await client.get(settings.GEOCODING_URL, params=params)
            response.raise_for_status()
            results = response.json().get("results", [])
        cities = []
        for item in results:
            try:
                location = LocationUpdateRequest(**item)
                if location.timezone is None:
                    continue
                cities.append({**location.model_dump(), "name": ", ".join(
                    dict.fromkeys(str(item[k]) for k in ("name", "admin1", "country") if item.get(k))
                )})
            except (ValidationError, TypeError):
                continue
        return cities
    except (httpx.HTTPError, ValueError, TypeError, AttributeError):
        raise HTTPException(503, "City search is unavailable. Please try again.")
