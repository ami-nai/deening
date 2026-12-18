"""Let users choose the prayer time calculation method and Asr madhab.

Revision ID: e4b8a1c3d2f5
Revises: c7d2e9a4b1f0
Create Date: 2026-12-12

Both columns are nullable: NULL follows what is common in the user's region.
"""
from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op

revision: str = "e4b8a1c3d2f5"
down_revision: Union[str, None] = "c7d2e9a4b1f0"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column("users", sa.Column("calc_method", sa.String(length=32), nullable=True))
    op.add_column("users", sa.Column("madhab", sa.String(length=16), nullable=True))


def downgrade() -> None:
    op.drop_column("users", "madhab")
    op.drop_column("users", "calc_method")
