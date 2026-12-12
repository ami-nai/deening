from dataclasses import dataclass
from datetime import date, datetime, timedelta, timezone
from zoneinfo import ZoneInfo

from adhanpy.PrayerTimes import PrayerTimes
from adhanpy.calculation.CalculationMethod import CalculationMethod
from adhanpy.calculation.CalculationParameters import CalculationParameters
from adhanpy.calculation.Madhab import Madhab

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

# Methods a user can choose, by the id the API uses. adhanpy's Moonsighting
# Committee method lacks that method's seasonal adjustments, so it is left out.
METHODS = {
    "muslim_world_league": CalculationMethod.MUSLIM_WORLD_LEAGUE,
    "karachi": CalculationMethod.KARACHI,
    "egyptian": CalculationMethod.EGYPTIAN,
    "umm_al_qura": CalculationMethod.UMM_AL_QURA,
    "dubai": CalculationMethod.DUBAI,
    "qatar": CalculationMethod.QATAR,
    "kuwait": CalculationMethod.KUWAIT,
    "north_america": CalculationMethod.NORTH_AMERICA,
    "singapore": CalculationMethod.SINGAPORE,
    "uoif": CalculationMethod.UOIF,
}

# Asr: "shafi" is the standard (Shafi'i, Maliki, Hanbali) one-shadow Asr;
# "hanafi" waits for a shadow twice the object's length.
MADHABS = {"shafi": Madhab.SHAFI, "hanafi": Madhab.HANAFI}

DEFAULT_METHOD = "muslim_world_league"
DEFAULT_MADHAB = "shafi"

_SOUTH_ASIA = ("karachi", "hanafi")
_NORTH_AMERICA = ("north_america", "shafi")

# What is commonly used where a timezone is, for users who haven't chosen.
_REGIONAL = {
    "Asia/Dhaka": _SOUTH_ASIA,
    "Asia/Karachi": _SOUTH_ASIA,
    "Asia/Kolkata": _SOUTH_ASIA,
    "Asia/Calcutta": _SOUTH_ASIA,
    "Asia/Kabul": _SOUTH_ASIA,
    "Asia/Riyadh": ("umm_al_qura", "shafi"),
    "Asia/Dubai": ("dubai", "shafi"),
    "Asia/Qatar": ("qatar", "shafi"),
    "Asia/Kuwait": ("kuwait", "shafi"),
    "Africa/Cairo": ("egyptian", "shafi"),
    "Asia/Singapore": ("singapore", "shafi"),
    "Asia/Kuala_Lumpur": ("singapore", "shafi"),
    "Asia/Jakarta": ("singapore", "shafi"),
    "Europe/Paris": ("uoif", "shafi"),
    "Europe/Istanbul": ("muslim_world_league", "hanafi"),
    **{
        f"America/{city}": _NORTH_AMERICA
        for city in (
            "New_York", "Chicago", "Denver", "Phoenix", "Los_Angeles",
            "Anchorage", "Detroit", "Boise", "Indiana/Indianapolis",
            "Toronto", "Vancouver", "Edmonton", "Winnipeg", "Halifax",
            "Regina", "St_Johns",
        )
    },
}


@dataclass(frozen=True)
class Calculation:
    method: str = DEFAULT_METHOD
    madhab: str = DEFAULT_MADHAB


def regional_calculation(tz: str | None) -> Calculation:
    """The method and Asr commonly used in a timezone's region."""
    method, madhab = _REGIONAL.get(tz or "", (DEFAULT_METHOD, DEFAULT_MADHAB))
    return Calculation(method, madhab)


def calculation_for(user: object) -> Calculation:
    """The user's chosen method and Asr; the regional one where unset."""
    region = regional_calculation(getattr(user, "timezone", None))
    method = getattr(user, "calc_method", None)
    madhab = getattr(user, "madhab", None)
    return Calculation(
        method if method in METHODS else region.method,
        madhab if madhab in MADHABS else region.madhab,
    )


def _parameters(calculation: Calculation) -> CalculationParameters:
    parameters = CalculationParameters(method=METHODS[calculation.method])
    parameters.madhab = MADHABS[calculation.madhab]
    return parameters


def get_prayer_times(
    latitude: float,
    longitude: float,
    day: date,
    tz: str,
    calculation: Calculation = Calculation(),
) -> dict[str, datetime]:
    """Return tz-aware prayer start times for one day, keyed by prayer name."""
    timezone_info = ZoneInfo(tz)
    # The library anchors solar calculations to a UTC date. Align solar noon
    # with the requested LOCAL date, including Pacific date-line timezones.
    anchor = day
    for _ in range(3):
        times = PrayerTimes(
            (latitude, longitude), datetime(anchor.year, anchor.month, anchor.day),
            calculation_parameters=_parameters(calculation), time_zone=timezone_info,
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
    calculation: Calculation = Calculation(),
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
        times = get_prayer_times(latitude, longitude, prayer_day, tz, calculation)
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
