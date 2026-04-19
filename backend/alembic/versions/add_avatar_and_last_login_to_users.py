"""Add avatar_url and last_login_at columns to users table

Revision ID: add_avatar_and_login
Revises: 38705edda47b
Create Date: 2026-04-19 10:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'add_avatar_and_login'
down_revision: Union[str, None] = '38705edda47b'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Add new columns: avatar_url and last_login_at."""
    op.add_column('users', sa.Column('avatar_url', sa.String(length=500), nullable=True))
    op.add_column('users', sa.Column('last_login_at', sa.DateTime(timezone=True), nullable=True))


def downgrade() -> None:
    """Remove the added columns."""
    op.drop_column('users', 'last_login_at')
    op.drop_column('users', 'avatar_url')
