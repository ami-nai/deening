import uuid
from datetime import datetime, timezone
from typing import TYPE_CHECKING

from sqlalchemy import String, Boolean, DateTime, Float
from sqlalchemy.orm import Mapped, mapped_column, relationship
from app.core.database import Base
from sqlalchemy.dialects.postgresql import UUID

if TYPE_CHECKING:
    from app.models.prayer_log import PrayerLog
    from app.models.user_stats import UserStats

class User(Base):
    __tablename__ = 'users'

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    username: Mapped[str] = mapped_column(String(30), unique=True, nullable=False)
    password_hash: Mapped[str] = mapped_column(String(255), nullable=False)
    email: Mapped[str | None] = mapped_column(String(255), unique=True, nullable=True)
    recovery_code: Mapped[str | None] = mapped_column(String(6), nullable=True)
    recovery_code_expires_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )
    timezone: Mapped[str] = mapped_column(String(64), nullable=False, default="UTC")
    latitude: Mapped[float | None] = mapped_column(Float, nullable=True)
    longitude: Mapped[float | None] = mapped_column(Float, nullable=True)
    # How prayer times are calculated. None follows what is common in the
    # user's region (prayer_times.regional_calculation).
    calc_method: Mapped[str | None] = mapped_column(String(32), nullable=True)
    madhab: Mapped[str | None] = mapped_column(String(16), nullable=True)
    # When first-run setup (location, method, Asr) was finished; None until then.
    setup_completed_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
    )
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)

    prayer_logs: Mapped[list["PrayerLog"]] = relationship(
        back_populates="user", passive_deletes=True
    )
    stats: Mapped["UserStats | None"] = relationship(
        back_populates="user", uselist=False, passive_deletes=True
    )