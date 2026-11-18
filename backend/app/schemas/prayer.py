from datetime import date, datetime

from pydantic import BaseModel

from app.models.prayer_log import PrayerLog, PrayerType


class PrayerActionRequest(BaseModel):
    date: date
    prayer: PrayerType


class PrayerLogResponse(BaseModel):
    id: str
    date: date
    prayer: PrayerType
    prayed_at: datetime

    @classmethod
    def from_model(cls, log: PrayerLog) -> "PrayerLogResponse":
        return cls(
            id=str(log.id),
            date=log.prayer_date,
            prayer=PrayerType(log.prayer),
            prayed_at=log.prayed_at,
        )


class MonthResponseItem(BaseModel):
    date: date
    count: int


# Month detail returns: {date: {prayer: bool, ...}}
MonthDetailResponse = dict[date, dict[PrayerType, bool]]


class PrayerStatusResponse(BaseModel):
    date: date
    prayers: dict[PrayerType, bool]
    current_prayer: PrayerType | None