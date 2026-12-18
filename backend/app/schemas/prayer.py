from datetime import date, datetime

from pydantic import BaseModel

from app.models.prayer_log import PrayerLog, PrayerType


class PrayerActionRequest(BaseModel):
    date: date
    prayer: PrayerType


class PrayerLogRequest(PrayerActionRequest):
    # Prayed after its time. Ignored for the current prayer, which is always
    # on time.
    kaza: bool = False


class PrayerLogResponse(BaseModel):
    id: str
    date: date
    prayer: PrayerType
    prayed_at: datetime
    kaza: bool = False
    # False when the prayer was already marked; the stored mark is returned
    # unchanged, and the client must not offer to undo it.
    created: bool = True

    @classmethod
    def from_model(cls, log: PrayerLog, created: bool = True) -> "PrayerLogResponse":
        return cls(
            id=str(log.id),
            date=log.prayer_date,
            prayer=PrayerType(log.prayer),
            prayed_at=log.prayed_at,
            kaza=bool(log.is_kaza),
            created=created,
        )


class MonthResponseItem(BaseModel):
    """Prayers prayed on time on one day."""

    date: date
    count: int


class MonthDetailResponse(BaseModel):
    """Per-day prayer flags for a month, and which of those were kaza.

    days: {date: {prayer: marked}} for days with at least one mark.
    kaza: {date: [prayer, ...]} for marks prayed after their time.
    """

    days: dict[date, dict[PrayerType, bool]]
    kaza: dict[date, list[PrayerType]]


class PrayerStatusResponse(BaseModel):
    """Calendar date and flags for current_prayer_date (previous day before Fajr).

    prayers: marked at all (on time or kaza), for the active prayer day.
    kaza_prayers: those of them prayed as kaza.
    backfill_from: the earliest prayer date that can still be marked.
    setup_complete: whether first-run setup is finished.
    """

    date: date
    prayers: dict[PrayerType, bool]
    kaza_prayers: list[PrayerType] = []
    current_prayer: PrayerType | None
    current_prayer_date: date | None = None
    current_prayer_marked: bool = False
    # When current_prayer's time ends: sunrise for Fazr, else the next
    # prayer's start. Between sunrise and Zuhr no prayer is current.
    current_prayer_ends_at: datetime | None = None
    next_prayer: PrayerType | None = None
    next_prayer_at: datetime | None = None
    backfill_from: date | None = None
    # False until first-run setup (location, method, Asr) is finished.
    setup_complete: bool = True
