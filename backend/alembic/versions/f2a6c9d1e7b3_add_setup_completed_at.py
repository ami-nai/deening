"""Record when a user finished first-run setup.

Revision ID: f2a6c9d1e7b3
Revises: e4b8a1c3d2f5
Create Date: 2026-12-12

Setup asks for a location, a calculation method and an Asr madhab before the
app can be used. NULL means setup isn't done yet.
"""
from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op

revision: str = "f2a6c9d1e7b3"
down_revision: Union[str, None] = "e4b8a1c3d2f5"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        "users",
        sa.Column("setup_completed_at", sa.DateTime(timezone=True), nullable=True),
    )


def downgrade() -> None:
    op.drop_column("users", "setup_completed_at")
