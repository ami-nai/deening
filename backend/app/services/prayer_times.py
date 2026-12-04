from datetime import date, datetime, timedelta, timezone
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
    timezone_info = ZoneInfo(tz)
    # The library anchors solar calculations to a UTC date. Align solar noon
    # with the requested LOCAL date, including Pacific date-line timezones.
    anchor = day
    for _ in range(3):
        times = PrayerTimes(
            (latitude, longitude), datetime(anchor.year, anchor.month, anchor.day),
            CALCULATION_METHOD, time_zone=timezone_info,
        )
        offset = (day - times.dhuhr.date()).days
        if offset == 0:
            return {_FIELD_MAP[field]: getattr(times, field) for field in _FIELD_MAP}
        anchor += timedelta(days=offset)
    raise ValueError("Could not align prayer schedule with local date")


def get_current_prayer_context(
    latitude: float,
    longitude: float,
    now: datetime,
    tz: str,
) -> tuple[str, date]:
    """Return the active prayer and the local date its window belongs to.

    Window of a prayer spans from its start time until the next prayer's start
    time; isha wraps around until the next day's fajr.
    """
    if now.tzinfo is None:
        raise ValueError("Current time must be timezone-aware")
    day = now.astimezone(ZoneInfo(tz)).date()
    instant = now.astimezone(timezone.utc)
    # Compare absolute instants, including prayers crossing midnight and DST.
    events = []
    for offset in (-1, 0, 1):
        prayer_day = day + timedelta(days=offset)
        times = get_prayer_times(latitude, longitude, prayer_day, tz)
        for prayer, start in times.items():
            start_utc = start.astimezone(timezone.utc)
            if start_utc <= instant:
                events.append((start_utc, prayer, prayer_day))
    if not events:
        raise ValueError("No prayer window available")
    _, prayer, prayer_day = max(events)
    return prayer, prayer_day


def get_current_prayer(latitude: float, longitude: float, now: datetime, tz: str) -> str:
    return get_current_prayer_context(latitude, longitude, now, tz)[0]
