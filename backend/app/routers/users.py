import httpx
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import ValidationError

from app.core.config import settings
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import get_current_user, get_db
from app.models.user import User
from app.schemas.user import LocationUpdateRequest, LocationResponse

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
    return LocationResponse(latitude=current_user.latitude,
                            longitude=current_user.longitude,
                            timezone=current_user.timezone)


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
