from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from pydantic import BaseModel, Field, field_validator

from app.services.prayer_times import DEFAULT_MADHAB, DEFAULT_METHOD, MADHABS, METHODS


class LocationUpdateRequest(BaseModel):
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    timezone: str | None = None

    @field_validator("timezone")
    @classmethod
    def validate_timezone(cls, v: str | None) -> str | None:
        if v is None:
            return None
        v = v.strip()
        if not v:
            return None
        if len(v) > 64:
            raise ValueError("Timezone is too long")
        try:
            ZoneInfo(v)
        except (ZoneInfoNotFoundError, ValueError):
            raise ValueError("Unknown timezone")
        return v


class LocationResponse(BaseModel):
    latitude: float | None
    longitude: float | None
    timezone: str
    # Today's start times at this location, local wall time ("HH:MM"), so the
    # user can check them against their mosque. None without a location, or
    # where a prayer has no time that day (polar regions).
    prayer_times: dict[str, str] | None = None
    # The method and Asr in use, and whether each follows the region.
    method: str = DEFAULT_METHOD
    madhab: str = DEFAULT_MADHAB
    method_is_auto: bool = True
    madhab_is_auto: bool = True
    # What the region would use, so "for your region" can name it.
    region_method: str = DEFAULT_METHOD
    region_madhab: str = DEFAULT_MADHAB
    setup_complete: bool = False


class CalculationRequest(BaseModel):
    # None follows what is common in the user's region.
    method: str | None = None
    madhab: str | None = None

    @field_validator("method")
    @classmethod
    def validate_method(cls, v: str | None) -> str | None:
        if v is not None and v not in METHODS:
            raise ValueError("Unknown calculation method")
        return v

    @field_validator("madhab")
    @classmethod
    def validate_madhab(cls, v: str | None) -> str | None:
        if v is not None and v not in MADHABS:
            raise ValueError("Unknown madhab")
        return v


class SetupRequest(CalculationRequest):
    """Finishes first-run setup. The method may follow the region (None), but
    the Asr madhab must be chosen: it is the person's, not their region's."""

    madhab: str
