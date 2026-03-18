# ============================================
# LOAD ENVIRONMENT VARIABLES FIRST
# ============================================
from dotenv import load_dotenv
load_dotenv()

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from contextlib import asynccontextmanager
from sqlalchemy import text

from app.config import settings
from app.utils.logger import logger
from app.database import init_db, close_db, async_session_factory
from app.models import Base, User  # noqa: F401
from app.routers.auth import router as auth_router
from app.routers import invoices, health


# ── Lifespan (startup & shutdown events) ──
@asynccontextmanager
async def lifespan(app: FastAPI):
    """Handle startup and shutdown events."""
    logger.info("🚀 Starting up %s...", settings.APP_NAME)
    logger.info("📌 Environment: %s", settings.APP_ENV)
    logger.info("🐘 Database host: %s", settings.POSTGRES_HOST)

    await init_db()

    # Initialize Firebase (non-blocking)
    try:
        from app.firebase_config import FirebaseConfig
        FirebaseConfig.initialize()
        logger.info("✅ Firebase Admin SDK initialized")
    except FileNotFoundError as e:
        logger.warning("⚠️ Firebase not configured: %s (invoice features disabled)", e)
    except Exception as e:
        logger.warning("⚠️ Firebase initialization failed: %s (invoice features disabled)", e)

    yield

    # Shutdown
    logger.info("🛑 Shutting down %s...", settings.APP_NAME)
    await close_db()


# ── Create FastAPI App ──
app = FastAPI(
    title=settings.APP_NAME,
    description="Invoice Scanner API — Upload, process, and manage invoices.",
    version="1.0.0",
    docs_url="/docs" if settings.DEBUG else None,
    redoc_url="/redoc" if settings.DEBUG else None,
    lifespan=lifespan,
)

# ── CORS Middleware ──
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # TODO: restrict in production
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ── Register Routers ──
app.include_router(auth_router, prefix="/api/v1/auth", tags=["Auth"])
app.include_router(invoices.router, prefix="/api/v1")
app.include_router(health.router)