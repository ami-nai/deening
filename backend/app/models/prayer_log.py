import enum
import uuid
from datetime import date, datetime, timezone

from sqlalchemy import (
    Boolean,
    Date,
    DateTime,
    ForeignKey,
    Index,
    String,
    UniqueConstraint,
    false,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Base


class PrayerType(str, enum.Enum):
    FAZR = "fazr"
    ZUHR = "zuhr"
    ASR = "asr"
    MAGHRIB = "maghrib"
    ISHA = "isha"

    def __str__(self) -> str:
        return self.value


class PrayerLog(Base):
    """One row per prayer marked. prayer_date is the local day the prayer belongs to."""

    __tablename__ = "prayer_logs"
    __table_args__ = (
        # one row per prayer per day — logging is an upsert
        UniqueConstraint(
            "user_id", "prayer_date", "prayer", name="uq_user_date_prayer"
        ),
        # speeds up the month grid: WHERE user_id = :id AND prayer_date BETWEEN ...
        Index("ix_prayer_logs_user_date", "user_id", "prayer_date"),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="CASCADE"),
        nullable=False,
    )
    prayer_date: Mapped[date] = mapped_column(Date, nullable=False)
    prayer: Mapped[str] = mapped_column(String(20), nullable=False)
    prayed_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=lambda: datetime.now(timezone.utc),
    )
    # Prayed after its time (qada). Shown in history but not counted in
    # totals or streaks.
    is_kaza: Mapped[bool] = mapped_column(
        Boolean, nullable=False, default=False, server_default=false()
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
    )

    user: Mapped["User"] = relationship(back_populates="prayer_logs", passive_deletes=True)