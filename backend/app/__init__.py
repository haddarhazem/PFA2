from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from contextlib import asynccontextmanager

from app.config import settings
from app.utils.logger import logger

@asynccontextmanager
async def lifespan(app: FastAPI):
    """Handle startup and shutdown events."""
    logger.info("🚀 Starting up %s...", settings.APP_NAME)
    logger.info("📌 Environment: %s", settings.APP_ENV)
    logger.info("🐘 Database: %s", settings.POSTGRES_HOST)

    #TODO: (SCRUM-31) Initialize database connection pool
    #TODO: (SCRUM-38) Initialize Firebase Admin SDK

    yield

    # Shutdown
    logger.info("🛑 Shutting down %s...", settings.APP_NAME)
    # TODO: (SCRUM-31) Close database connection pool

# Create FastAPI app with lifespan
app = FastAPI(
    title=settings.APP_NAME,
    version="1.0.0",
    description="Invoice Scanner API — Upload, process, and manage invoices.",
    docs_url="/docs" if settings.DEBUG else None,
    redoc_url="/redoc" if settings.DEBUG else None,
    lifespan=lifespan
)

# CORS middleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # TODO: Restrict in production
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Register Routers
# TODO: (SCRUM-33): app.include_router(auth_router, prefix="/api/v1/auth", tags=["Auth"])
# TODO: (SCRUM-45): app.include_router(invoices_router, prefix="/api/v1/invoices", tags=["Invoices"])

# ── Health Check ── 
@app.get(
    "/health",
    tags=["Health"],
    summary="Health check endpoint",
    response_description="Returns the status of the API",
)
async def health_check():
    """Check if the API is running."""
    return{
        "status": "healthy",
        "app": settings.APP_NAME,
        "environment": settings.APP_ENV,
    }