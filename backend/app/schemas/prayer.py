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

    @classmethod
    def from_model(cls, log: PrayerLog) -> "PrayerLogResponse":
        return cls(
            id=str(log.id),
            date=log.prayer_date,
            prayer=PrayerType(log.prayer),
            prayed_at=log.prayed_at,
            kaza=bool(log.is_kaza),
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
    """

    date: date
    prayers: dict[PrayerType, bool]
    kaza_prayers: list[PrayerType] = []
    current_prayer: PrayerType | None
    current_prayer_date: date | None = None
    current_prayer_marked: bool = False
    backfill_from: date | None = None
