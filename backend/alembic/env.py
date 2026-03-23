import asyncio
import sys
from logging.config import fileConfig

from sqlalchemy import pool
from sqlalchemy.engine import Connection
from sqlalchemy.ext.asyncio import async_engine_from_config

from alembic import context

# ── Import your models and Base ──────────────────────────────────
from app.database import Base

# Import ALL your models so Alembic can detect them
from app.models import *   # adjust if your models/__init__.py exists
from app.config import settings
# OR import them explicitly:
# from app.models.user import User
# from app.models.invoice import Invoice

# ── Alembic Config ───────────────────────────────────────────────
config = context.config

# Read logging config from alembic.ini
if config.config_file_name is not None:
    fileConfig(config.config_file_name)

# Tell Alembic about your models
target_metadata = Base.metadata

# Read DATABASE_URL from application settings
config.set_main_option("sqlalchemy.url", settings.DATABASE_URL)

# ── Offline migrations (without DB connection) ───────────────────
def run_migrations_offline() -> None:
    url = config.get_main_option("sqlalchemy.url")
    context.configure(
        url=url,
        target_metadata=target_metadata,
        literal_binds=True,
        dialect_opts={"paramstyle": "named"},
    )
    with context.begin_transaction():
        context.run_migrations()

# ── Online migrations (with DB connection) ───────────────────────
def do_run_migrations(connection: Connection) -> None:
    context.configure(
        connection=connection,
        target_metadata=target_metadata
    )
    with context.begin_transaction():
        context.run_migrations()

async def run_async_migrations() -> None:
    connectable = async_engine_from_config(
        config.get_section(config.config_ini_section, {}),
        prefix="sqlalchemy.",
        poolclass=pool.NullPool,
    )
    async with connectable.connect() as connection:
        await connection.run_sync(do_run_migrations)
    await connectable.dispose()

def run_migrations_online() -> None:
    asyncio.run(run_async_migrations())

# ── Entry point ──────────────────────────────────────────────────

# Fix for Windows [WinError 64] with asyncpg
if sys.platform.startswith("win"):
    asyncio.set_event_loop_policy(asyncio.WindowsSelectorEventLoopPolicy())

if context.is_offline_mode():
    run_migrations_offline()
else:
    run_migrations_online()