# ruff: noqa: E402
# ============================================
# LOAD ENVIRONMENT VARIABLES FIRST
# ============================================
from dotenv import load_dotenv

load_dotenv()

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from contextlib import asynccontextmanager
from prometheus_fastapi_instrumentator import Instrumentator
import os

from app.config import settings
from app.utils.logger import logger
from app.database import init_db, close_db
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
        logger.warning(
            "⚠️ Firebase initialization failed: %s (invoice features disabled)", e
        )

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
origins = [
    "http://localhost",
    "http://localhost:8000",
    "http://127.0.0.1:8000",
    "http://localhost:3000",  

    # Flutter Android emulator
    "http://10.0.2.2:8000",       # Android Studio emulator
    "http://10.0.3.2:8000",

    # Staging server
    "http://209.38.201.133:8001",

    # Production server
    "http://209.38.201.133:8000", 
]

app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ── Register Routers ──
app.include_router(auth_router, prefix="/api/v1/auth", tags=["Auth"])
app.include_router(invoices.router, prefix="/api/v1")
app.include_router(health.router)

# ── Prometheus Metrics ──
# Request count, latency and status codes per endpoint, exposed at GET /metrics.
# /metrics is scraped over the internal Docker network and blocked in NGINX.
Instrumentator(
    excluded_handlers=["/metrics", "/api/v1/health"],
).instrument(app).expose(app, endpoint="/metrics", include_in_schema=False)

# ── Serve Static Files ──
# Create static directory if it doesn't exist
static_dir = os.path.join(os.path.dirname(__file__), "../static")
os.makedirs(static_dir, exist_ok=True)

# Mount static files for serving avatar images
app.mount("/static", StaticFiles(directory=static_dir), name="static")
