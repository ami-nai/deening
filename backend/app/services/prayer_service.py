from datetime import date, datetime, timedelta, timezone
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from sqlalchemy import delete, func, select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.prayer_log import PrayerLog, PrayerType
from app.models.user import User
from app.models.user_stats import UserStats
from app.services.prayer_times import calculation_for, get_current_prayer_context

COMPLETE_DAY_COUNT = 5

# How many prayer days before the current one can still be marked, for when
# someone forgot to tap. Older days are read-only.
BACKFILL_DAYS = 3

PRAYER_ORDER = [p.value for p in PrayerType]


class PrayerLogError(ValueError):
    """A mark the rules don't allow: a prayer not yet due, or too far back."""


def _active_prayer_context(user: User, now: datetime) -> tuple[str | None, date]:
    """The current prayer and the prayer day it belongs to.

    Without a location (or in polar day/night) there is no current prayer,
    and the day is the user's local calendar date.
    """
    try:
        tzinfo = ZoneInfo(user.timezone)
    except Exception:
        tzinfo = ZoneInfo("UTC")
    today = now.astimezone(tzinfo).date()
    if user.latitude is not None and user.longitude is not None:
        try:
            return get_current_prayer_context(
                user.latitude, user.longitude, now, user.timezone,
                calculation_for(user),
            )
        except (ValueError, RuntimeError, ZoneInfoNotFoundError):
            pass
    return None, today


def check_log_allowed(
    prayer_date: date,
    prayer: str,
    kaza: bool,
    active_prayer: str | None,
    active_day: date,
) -> bool:
    """Validate a mark and return whether it is stored as kaza.

    The current prayer is always on time. Earlier prayers, today or within
    the backfill window, are on time or kaza as the user says.
    """
    if prayer_date > active_day:
        raise PrayerLogError("This prayer's time hasn't started yet.")
    if prayer_date < active_day - timedelta(days=BACKFILL_DAYS):
        raise PrayerLogError(
            f"Only the last {BACKFILL_DAYS} days can be marked."
        )
    if prayer_date == active_day and active_prayer is not None:
        if PRAYER_ORDER.index(prayer) > PRAYER_ORDER.index(active_prayer):
            raise PrayerLogError("This prayer's time hasn't started yet.")
        if prayer == active_prayer:
            return False
    return kaza


async def log_prayer(
    user: User,
    prayer_date: date,
    prayer: PrayerType,
    db: AsyncSession,
    kaza: bool = False,
) -> PrayerLog:
    now = datetime.now(timezone.utc)
    active_prayer, active_day = _active_prayer_context(user, now)
    is_kaza = check_log_allowed(
        prayer_date, prayer.value, kaza, active_prayer, active_day
    )
    stmt = (
        pg_insert(PrayerLog)
        .values(
            user_id=user.id,
            prayer_date=prayer_date,
            prayer=prayer.value,
            prayed_at=now,
            is_kaza=is_kaza,
        )
        .on_conflict_do_nothing(
            index_elements=["user_id", "prayer_date", "prayer"]
        )
        .returning(PrayerLog.id)
    )

    result = await db.execute(stmt)
    inserted = result.first()

    # Only prayers prayed on time count towards the total.
    if inserted is not None and not is_kaza:
        await _increment_total(user.id, db)

    await db.commit()

    row = await db.execute(
        select(PrayerLog).where(
            PrayerLog.user_id == user.id,
            PrayerLog.prayer_date == prayer_date,
            PrayerLog.prayer == prayer.value,
        )
    )
    return row.scalar_one()


async def unlog_prayer(
    user: User, prayer_date: date, prayer: PrayerType, db: AsyncSession
) -> None:
    result = await db.execute(
        delete(PrayerLog)
        .where(
            PrayerLog.user_id == user.id,
            PrayerLog.prayer_date == prayer_date,
            PrayerLog.prayer == prayer.value,
        )
        .returning(PrayerLog.is_kaza)
    )
    deleted = result.all()

    if deleted and not deleted[0][0]:
        await _decrement_total(user.id, db)

    await db.commit()


async def get_month(
    user: User, month: str, db: AsyncSession
) -> list[dict[str, object]]:
    year, month_number = (int(part) for part in month.split("-"))
    start = date(year, month_number, 1)
    if month_number == 12:
        end = date(year + 1, 1, 1) - timedelta(days=1)
    else:
        end = date(year, month_number + 1, 1) - timedelta(days=1)

    result = await db.execute(
        select(PrayerLog.prayer_date, func.count())
        .where(
            PrayerLog.user_id == user.id,
            PrayerLog.prayer_date >= start,
            PrayerLog.prayer_date <= end,
            PrayerLog.is_kaza.is_(False),
        )
        .group_by(PrayerLog.prayer_date)
        .order_by(PrayerLog.prayer_date)
    )

    # Counts prayers prayed on time; kaza is shown in the detail, not counted.
    return [{"date": row[0], "count": row[1]} for row in result.all()]


async def get_month_detail(
    user: User, month: str, db: AsyncSession
) -> dict[str, object]:
    """Return per-prayer flags for each day in the month, and the kaza ones.

    Format: {"days": {date: {"fazr": true, "zuhr": false, ...}},
             "kaza": {date: ["asr", ...]}}
    """
    year, month_number = (int(part) for part in month.split("-"))
    start = date(year, month_number, 1)
    if month_number == 12:
        end = date(year + 1, 1, 1) - timedelta(days=1)
    else:
        end = date(year, month_number + 1, 1) - timedelta(days=1)

    result = await db.execute(
        select(PrayerLog.prayer_date, PrayerLog.prayer, PrayerLog.is_kaza)
        .where(
            PrayerLog.user_id == user.id,
            PrayerLog.prayer_date >= start,
            PrayerLog.prayer_date <= end,
        )
        .order_by(PrayerLog.prayer_date)
    )

    days: dict[date, dict[str, bool]] = {}
    kaza: dict[date, list[str]] = {}
    for prayer_date, prayer, is_kaza in result.all():
        if prayer_date not in days:
            days[prayer_date] = {p.value: False for p in PrayerType}
        days[prayer_date][prayer] = True
        if is_kaza:
            kaza.setdefault(prayer_date, []).append(prayer)

    return {"days": days, "kaza": kaza}


async def get_status(user: User, db: AsyncSession) -> dict[str, object]:
    try:
        tzinfo = ZoneInfo(user.timezone)
    except Exception:
        tzinfo = ZoneInfo("UTC")

    # Use one instant for both the calendar date and the active prayer window.
    now = datetime.now(timezone.utc)
    today = now.astimezone(tzinfo).date()
    # Without a location, or in polar day/night, there is no current prayer:
    # don't guess one, and keep the saved history reachable.
    current_prayer, prayer_day = _active_prayer_context(user, now)
    current_prayer_date = prayer_day if current_prayer is not None else None

    # Home cards share one prayer day, rolling over at Fajr, not midnight.
    result = await db.execute(
        select(PrayerLog.prayer_date, PrayerLog.prayer, PrayerLog.is_kaza).where(
            PrayerLog.user_id == user.id,
            PrayerLog.prayer_date == prayer_day,
        )
    )
    rows = result.all()
    marked = {(row[0], row[1]) for row in rows}
    kaza = [row[1] for row in rows if row[2] and row[0] == prayer_day]
    return {
        "date": today,
        "prayers": {p.value: (prayer_day, p.value) in marked for p in PrayerType},
        "kaza_prayers": [p for p in PRAYER_ORDER if p in kaza],
        "current_prayer": current_prayer,
        "current_prayer_date": current_prayer_date,
        "current_prayer_marked": (current_prayer_date, current_prayer) in marked,
        "backfill_from": prayer_day - timedelta(days=BACKFILL_DAYS),
    }


async def get_stats(user: User, db: AsyncSession) -> dict[str, int]:
    stats = await _ensure_stats(db, user.id)

    complete_dates = await _get_complete_dates(user.id, db)
    current_streak = _current_streak(complete_dates, user.timezone)
    longest_streak = _longest_streak(complete_dates)

    return {
        "total_prayed": stats.total_prayed,
        "current_streak": current_streak,
        "longest_streak": longest_streak,
    }


async def _get_complete_dates(user_id: object, db: AsyncSession) -> set[date]:
    # A day is complete when all five were prayed on time.
    result = await db.execute(
        select(PrayerLog.prayer_date, func.count())
        .where(PrayerLog.user_id == user_id, PrayerLog.is_kaza.is_(False))
        .group_by(PrayerLog.prayer_date)
    )
    return {
        row[0]
        for row in result.all()
        if row[1] == COMPLETE_DAY_COUNT
    }


def _current_streak(complete_dates: set[date], tz: str) -> int:
    try:
        today = datetime.now(ZoneInfo(tz)).date()
    except Exception:
        today = datetime.now(timezone.utc).date()

    cursor = today if today in complete_dates else today - timedelta(days=1)
    streak = 0
    while cursor in complete_dates:
        streak += 1
        cursor -= timedelta(days=1)
    return streak


def _longest_streak(complete_dates: set[date]) -> int:
    longest = 0
    run = 0
    previous: date | None = None
    for day in sorted(complete_dates):
        if previous is not None and (day - previous).days == 1:
            run += 1
        else:
            run = 1
        longest = max(longest, run)
        previous = day
    return longest


async def _increment_total(user_id: object, db: AsyncSession) -> None:
    stats = await _ensure_stats(db, user_id)
    stats.total_prayed += 1


async def _decrement_total(user_id: object, db: AsyncSession) -> None:
    stats = await _ensure_stats(db, user_id)
    stats.total_prayed = max(0, stats.total_prayed - 1)


async def _ensure_stats(db: AsyncSession, user_id: object) -> UserStats:
    result = await db.execute(
        select(UserStats)
        .where(UserStats.user_id == user_id)
        .with_for_update()
    )
    stats = result.scalar_one_or_none()
    if stats is None:
        stats = UserStats(
            user_id=user_id,
            total_prayed=0,
            current_streak=0,
            longest_streak=0,
        )
        db.add(stats)
        await db.flush()
    return stats