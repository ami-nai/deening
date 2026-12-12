"""Mark prayers prayed after their time (kaza).

Revision ID: c7d2e9a4b1f0
Revises: a391ef42b780
"""
from alembic import op
import sqlalchemy as sa

revision = 'c7d2e9a4b1f0'
down_revision = 'a391ef42b780'
branch_labels = None
depends_on = None


def upgrade():
    # Existing logs were all marked in the moment, so they stay on time.
    op.add_column(
        'prayer_logs',
        sa.Column('is_kaza', sa.Boolean(), nullable=False, server_default=sa.false()),
    )


def downgrade():
    op.drop_column('prayer_logs', 'is_kaza')
