"""remove avatar_url column - avatars now stored in firebase

Revision ID: remove_avatar_url
Revises: 38705edda47b
Create Date: 2026-04-20 10:00:00.000000

"""
from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision = 'remove_avatar_url'
down_revision = '38705edda47b'
branch_labels = None
depends_on = None


def upgrade() -> None:
    # Remove avatar_url column from users table
    # Avatars are now stored in Firebase Storage and referenced by user_id only
    op.drop_column('users', 'avatar_url')


def downgrade() -> None:
    # Re-add avatar_url column if needed for rollback
    op.add_column('users',
        sa.Column('avatar_url', sa.String(500), nullable=True)
    )
