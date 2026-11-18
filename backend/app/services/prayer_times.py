from datetime import date, datetime, timezone
from zoneinfo import ZoneInfo

from adhanpy.PrayerTimes import PrayerTimes
from adhanpy.calculation.CalculationMethod import CalculationMethod

CALCULATION_METHOD = CalculationMethod.MUSLIM_WORLD_LEAGUE

# order of the five prayers across the day
PRAYER_ORDER = ["fazr", "zuhr", "asr", "maghrib", "isha"]

# adhanpy field name -> our prayer name
_FIELD_MAP = {
    "fajr": "fazr",
    "dhuhr": "zuhr",
    "asr": "asr",
    "maghrib": "maghrib",
    "isha": "isha",
}


def get_prayer_times(
    latitude: float,
    longitude: float,
    day: date,
    tz: str,
) -> dict[str, datetime]:
    """Return tz-aware prayer start times for one day, keyed by prayer name."""
    try:
        timezone_info = ZoneInfo(tz)
    except Exception:
        timezone_info = ZoneInfo("UTC")

    times = PrayerTimes(
        (latitude, longitude),
        datetime(day.year, day.month, day.day),
        CALCULATION_METHOD,
        time_zone=timezone_info,
    )

    return {
        _FIELD_MAP[field]: getattr(times, field)
        for field in _FIELD_MAP
    }


def get_current_prayer(
    latitude: float,
    longitude: float,
    now: datetime,
    tz: str,
) -> str | None:
    """Return the prayer whose window `now` falls in, or None if unavailable.

    Window of a prayer spans from its start time until the next prayer's start
    time; isha wraps around until the next day's fajr.
    """
    try:
        timezone_info = ZoneInfo(tz)
    except Exception:
        timezone_info = ZoneInfo("UTC")

    local_now = now.astimezone(timezone_info)
    day = local_now.date()
    times = get_prayer_times(latitude, longitude, day, tz)

    current: str | None = None
    for prayer in PRAYER_ORDER:
        start = times[prayer]
        if local_now >= start:
            current = prayer
        else:
            break

    if current is None:
        # before fajr -> still in the previous night's isha window
        current = "isha"

    return current