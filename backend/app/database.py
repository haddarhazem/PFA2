from sqlalchemy.ext.asyncio import (
    create_async_engine,
    async_sessionmaker,
    AsyncSession,
    AsyncEngine,
)
from sqlalchemy.orm import DeclarativeBase
from typing import AsyncGenerator

from app.config import settings
from app.utils.logger import logger


# ── Async Engine with Connection Pool ──
engine: AsyncEngine = create_async_engine(
    settings.DATABASE_URL,
    echo=settings.DEBUG,          # Log SQL queries in development
    pool_size=20,                 # Max persistent connections in the pool
    max_overflow=10,              # Extra connections allowed beyond pool_size
    pool_timeout=30,              # Seconds to wait for a connection from pool
    pool_recycle=1800,            # Recycle connections after 30 minutes
    pool_pre_ping=True,           # Verify connection is alive before using it
)

# ── Async Session Factory ──
async_session_factory = async_sessionmaker(
    bind=engine,
    class_=AsyncSession,
    expire_on_commit=False,       # Don't expire objects after commit (needed for async)
    autocommit=False,
    autoflush=False,
)


# ── Base Model (all models inherit from this) ──
class Base(DeclarativeBase):
    """Base class for all SQLAlchemy ORM models."""
    pass


# ── Dependency: Get DB Session ──
async def get_db() -> AsyncGenerator[AsyncSession, None]:
    """
    FastAPI dependency that provides an async database session.

    Usage in routes:
        @router.get("/items")
        async def get_items(db: AsyncSession = Depends(get_db)):
            ...

    The session is automatically closed after the request completes.
    """
    async with async_session_factory() as session:
        try:
            yield session
            await session.commit()
        except Exception:
            await session.rollback()
            raise
        finally:
            await session.close()


# ── Startup: Create Tables ──
async def init_db() -> None:
    """
    Create all database tables on startup.

    This uses Base.metadata.create_all() which only creates tables
    that don't already exist (safe to run multiple times).

    In production, use Alembic migrations instead.
    """
    logger.info("🗄️  Initializing database tables...")
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    logger.info("✅ Database tables created successfully.")


# ── Shutdown: Close Connection Pool ──
async def close_db() -> None:
    """
    Dispose of the connection pool on shutdown.

    This cleanly closes all connections in the pool.
    """
    logger.info("🔌 Closing database connection pool...")
    await engine.dispose()
    logger.info("✅ Database connection pool closed.")

