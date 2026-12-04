from datetime import date, datetime, timedelta, timezone
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from sqlalchemy import delete, func, select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.prayer_log import PrayerLog, PrayerType
from app.models.user import User
from app.models.user_stats import UserStats
from app.services.prayer_times import get_current_prayer_context

COMPLETE_DAY_COUNT = 5


async def log_prayer(
    user: User, prayer_date: date, prayer: PrayerType, db: AsyncSession
) -> PrayerLog:
    stmt = (
        pg_insert(PrayerLog)
        .values(
            user_id=user.id,
            prayer_date=prayer_date,
            prayer=prayer.value,
            prayed_at=datetime.now(timezone.utc),
        )
        .on_conflict_do_nothing(
            index_elements=["user_id", "prayer_date", "prayer"]
        )
        .returning(PrayerLog.id)
    )

    result = await db.execute(stmt)
    inserted = result.first()

    if inserted is not None:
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
        delete(PrayerLog).where(
            PrayerLog.user_id == user.id,
            PrayerLog.prayer_date == prayer_date,
            PrayerLog.prayer == prayer.value,
        )
    )

    if result.rowcount > 0:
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
        )
        .group_by(PrayerLog.prayer_date)
        .order_by(PrayerLog.prayer_date)
    )

    return [{"date": row[0], "count": row[1]} for row in result.all()]


async def get_month_detail(
    user: User, month: str, db: AsyncSession
) -> dict[date, dict[str, bool]]:
    """Return per-prayer flags for each day in the month.
    
    Format: {date(2026-04-01): {"fazr": true, "zuhr": false, ...}, ...}
    """
    year, month_number = (int(part) for part in month.split("-"))
    start = date(year, month_number, 1)
    if month_number == 12:
        end = date(year + 1, 1, 1) - timedelta(days=1)
    else:
        end = date(year, month_number + 1, 1) - timedelta(days=1)

    result = await db.execute(
        select(PrayerLog.prayer_date, PrayerLog.prayer)
        .where(
            PrayerLog.user_id == user.id,
            PrayerLog.prayer_date >= start,
            PrayerLog.prayer_date <= end,
        )
        .order_by(PrayerLog.prayer_date)
    )

    # Build map: date -> {prayer: bool}
    detail: dict[date, dict[str, bool]] = {}
    for row in result.all():
        prayer_date = row[0]
        prayer = row[1]
        if prayer_date not in detail:
            detail[prayer_date] = {p.value: False for p in PrayerType}
        detail[prayer_date][prayer] = True

    return detail


async def get_status(user: User, db: AsyncSession) -> dict[str, object]:
    try:
        tzinfo = ZoneInfo(user.timezone)
    except Exception:
        tzinfo = ZoneInfo("UTC")

    # Use one instant for both the calendar date and the active prayer window.
    now = datetime.now(timezone.utc)
    today = now.astimezone(tzinfo).date()
    current_prayer = None
    current_prayer_date = None
    if user.latitude is not None and user.longitude is not None:
        try:
            current_prayer, current_prayer_date = get_current_prayer_context(
                user.latitude, user.longitude, now, user.timezone,
            )
        except (ValueError, RuntimeError, ZoneInfoNotFoundError):
            # Polar day/night or invalid timezone: do not guess a prayer or
            # prevent the user from accessing their saved history.
            pass

    # Home cards share one prayer day, rolling over at Fajr, not midnight.
    prayer_day = current_prayer_date or today
    result = await db.execute(
        select(PrayerLog.prayer_date, PrayerLog.prayer).where(
            PrayerLog.user_id == user.id,
            PrayerLog.prayer_date == prayer_day,
        )
    )
    marked = {(row[0], row[1]) for row in result.all()}
    return {
        "date": today,
        "prayers": {p.value: (prayer_day, p.value) in marked for p in PrayerType},
        "current_prayer": current_prayer,
        "current_prayer_date": current_prayer_date,
        "current_prayer_marked": (current_prayer_date, current_prayer) in marked,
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
    result = await db.execute(
        select(PrayerLog.prayer_date, func.count())
        .where(PrayerLog.user_id == user_id)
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