import os
import sys
from pathlib import Path
from dotenv import load_dotenv

# Load .env file before any imports
backend_root = Path(__file__).parent.parent
load_dotenv(backend_root / ".env")

# Add backend root to path
sys.path.insert(0, str(backend_root))

# Ensure test environment variables are set before importing app modules
os.environ.setdefault("JWT_SECRET_KEY", "test-secret-key-for-unit-tests")
os.environ.setdefault("JWT_ALGORITHM", "HS256")
os.environ.setdefault("ACCESS_TOKEN_EXPIRE_MINUTES", "15")
os.environ.setdefault("REFRESH_TOKEN_EXPIRE_DAYS", "7")
os.environ.setdefault("APP_ENV", "testing")
os.environ.setdefault("APP_NAME", "PFA2-Test")
os.environ.setdefault("DEBUG", "true")
os.environ.setdefault("POSTGRES_USER", "testuser")
os.environ.setdefault("POSTGRES_PASSWORD", "testpass")
os.environ.setdefault("POSTGRES_DB", "testdb")
os.environ.setdefault("POSTGRES_HOST", "localhost")
os.environ.setdefault("POSTGRES_PORT", "5432")
os.environ.setdefault(
    "DATABASE_URL", "postgresql+asyncpg://testuser:testpass@localhost:5432/testdb"
)
os.environ.setdefault("FIREBASE_STORAGE_BUCKET", "test-bucket")
