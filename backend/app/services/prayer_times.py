from dataclasses import dataclass
from datetime import date, datetime, timedelta, timezone
from zoneinfo import ZoneInfo

from adhanpy.PrayerTimes import PrayerTimes
from adhanpy.calculation.CalculationMethod import CalculationMethod
from adhanpy.calculation.CalculationParameters import CalculationParameters
from adhanpy.calculation.HighLatitudeRule import HighLatitudeRule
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
    # Far from the equator in summer (from about 47-55 degrees, by method) the
    # sky never gets dark enough for the method's angle. The library's default
    # then puts Fajr and Isha both at the middle of the night, so Fajr would be
    # far too early and Isha would have no time. The twilight-angle rule keeps
    # Fajr within the last angle/60 of the night and Isha within the first
    # (Aladhan's default). It changes nothing below about 45 degrees.
    parameters.high_latitude_rule = HighLatitudeRule.TWILIGHT_ANGLE
    return parameters


# Sunrise ends Fazr's time; nothing is due again until Zuhr.
SUNRISE = "sunrise"
_DAY_ORDER = ["fazr", SUNRISE, "zuhr", "asr", "maghrib", "isha"]


def get_day_schedule(
    latitude: float,
    longitude: float,
    day: date,
    tz: str,
    calculation: Calculation = Calculation(),
) -> dict[str, datetime]:
    """Return tz-aware start times for one day: the five prayers and sunrise."""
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
            schedule = {_FIELD_MAP[field]: getattr(times, field) for field in _FIELD_MAP}
            schedule[SUNRISE] = times.sunrise
            return schedule
        anchor += timedelta(days=offset)
    raise ValueError("Could not align prayer schedule with local date")


def get_prayer_times(
    latitude: float,
    longitude: float,
    day: date,
    tz: str,
    calculation: Calculation = Calculation(),
) -> dict[str, datetime]:
    """Return tz-aware prayer start times for one day, keyed by prayer name."""
    schedule = get_day_schedule(latitude, longitude, day, tz, calculation)
    return {prayer: schedule[prayer] for prayer in PRAYER_ORDER}


@dataclass(frozen=True)
class PrayerWindow:
    """Where the day stands at one instant.

    prayer: the prayer whose time is in progress, or None between sunrise and
        Zuhr, when none is.
    day: the prayer day, which starts at Fajr, so before Fajr it is yesterday.
    ends_at: when prayer's time ends: sunrise for Fazr, else the next
        prayer's start (Isha runs until the next Fajr). None with no prayer.
    next_prayer, next_at: the next prayer to start, and when.
    """

    prayer: str | None
    day: date
    ends_at: datetime | None
    next_prayer: str
    next_at: datetime


def get_prayer_window(
    latitude: float,
    longitude: float,
    now: datetime,
    tz: str,
    calculation: Calculation = Calculation(),
) -> PrayerWindow:
    """Return the prayer window around now. Instants are in UTC."""
    if now.tzinfo is None:
        raise ValueError("Current time must be timezone-aware")
    day = now.astimezone(ZoneInfo(tz)).date()
    instant = now.astimezone(timezone.utc)
    # Compare absolute instants, including prayers crossing midnight and DST.
    events = []
    for offset in (-1, 0, 1):
        prayer_day = day + timedelta(days=offset)
        schedule = get_day_schedule(latitude, longitude, prayer_day, tz, calculation)
        for name, start in schedule.items():
            events.append((start.astimezone(timezone.utc), name, prayer_day))
    events.sort()
    # Near the Arctic Circle in June, a fixed-interval Isha (Umm al-Qura and
    # Qatar: Maghrib + 90 minutes) can fall after the next Fajr. The windows
    # would then be wrong, so treat the day like polar day: no guessing.
    sequence = [(prayer_day, _DAY_ORDER.index(name)) for _, name, prayer_day in events]
    if sequence != sorted(sequence):
        raise ValueError("Prayer times are out of order")
    past = [event for event in events if event[0] <= instant]
    ahead = [event for event in events if event[0] > instant]
    upcoming = [event for event in ahead if event[1] != SUNRISE]
    if not past or not upcoming:
        raise ValueError("No prayer window available")
    _, name, prayer_day = past[-1]
    next_at, next_prayer, _ = upcoming[0]
    if name == SUNRISE:
        return PrayerWindow(None, prayer_day, None, next_prayer, next_at)
    return PrayerWindow(name, prayer_day, ahead[0][0], next_prayer, next_at)


def get_current_prayer_context(
    latitude: float,
    longitude: float,
    now: datetime,
    tz: str,
    calculation: Calculation = Calculation(),
) -> tuple[str | None, date]:
    """Return the prayer in progress (None between sunrise and Zuhr) and the
    prayer day it belongs to."""
    window = get_prayer_window(latitude, longitude, now, tz, calculation)
    return window.prayer, window.day
