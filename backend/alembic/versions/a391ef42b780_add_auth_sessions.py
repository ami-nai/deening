"""Add revocable per-login sessions.

Revision ID: a391ef42b780
Revises: dd72804c01b5
"""
from alembic import op
import sqlalchemy as sa

revision = 'a391ef42b780'
down_revision = 'dd72804c01b5'
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        'auth_sessions',
        sa.Column('id', sa.UUID(), primary_key=True),
        sa.Column('user_id', sa.UUID(), sa.ForeignKey('users.id', ondelete='CASCADE'), nullable=False),
        sa.Column('expires_at', sa.DateTime(timezone=True), nullable=False),
        sa.Column('revoked_at', sa.DateTime(timezone=True), nullable=True),
    )
    op.create_index('ix_auth_sessions_user_id', 'auth_sessions', ['user_id'])


def downgrade():
    op.drop_table('auth_sessions')
