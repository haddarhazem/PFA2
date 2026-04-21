"""merge diverging heads

Revision ID: cd205577119d
Revises: add_avatar_and_login, remove_avatar_url
Create Date: 2026-04-21 21:55:33.372632

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'cd205577119d'
down_revision: Union[str, None] = ('add_avatar_and_login', 'remove_avatar_url')
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    pass


def downgrade() -> None:
    pass
