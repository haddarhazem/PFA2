# ============================================
# LOAD ENVIRONMENT VARIABLES FIRST
# ============================================
from dotenv import load_dotenv
load_dotenv()  # Load .env file

# Now import everything else


from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from contextlib import asynccontextmanager
from sqlalchemy import text

from app.config import settings
from app.utils.logger import logger
from app.database import init_db, close_db, async_session_factory
from app.models import Base, User

from app.firebase_config import FirebaseConfig
from app.utils.logger import logger

from app.routers import invoices



# ── Lifespan (startup & shutdown events) ──
@asynccontextmanager
async def lifespan(app: FastAPI):
    """Handle startup and shutdown events."""
    logger.info("🚀 Starting up %s...", settings.APP_NAME)
    logger.info("📌 Environment: %s", settings.APP_ENV)
    logger.info("🐘 Database host: %s", settings.POSTGRES_HOST)

    await init_db()

    # Initialize Firebase
    try:
        FirebaseConfig.initialize()
        logger.info("✅ Firebase Admin SDK initialized")
    except Exception as e:
        logger.error(f"Failed to initialize Firebase: {e}")
        raise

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

app.include_router(invoices.router, prefix="/api/v1")


# ── CORS Middleware ──
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # TODO: restrict in production
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# ── Register Routers ──
# TODO: (SCRUM-33) app.include_router(auth_router, prefix="/api/v1/auth", tags=["Auth"])
# TODO: (SCRUM-45) app.include_router(invoices_router, prefix="/api/v1/invoices", tags=["Invoices"])


# ── Health Check ──
@app.get(
    "/health",
    tags=["Health"],
    summary="Health check endpoint",
    response_description="Returns the status of the API",
)
async def health_check():
    """Check if the API is running."""
    db_status = "unhealthy"
    
    try:
        async with async_session_factory() as session:
            await session.execute(text("SELECT 1"))
            db_status = "healthy"
    except Exception as e:
        logger.error("❌ Database health check failed: %s", str(e))
        db_status = f"unhealthy: {str(e)}"
    return {
        "status": "healthy",
        "app_name": settings.APP_NAME,
        "environment": settings.APP_ENV,
        "database": db_status,
    }