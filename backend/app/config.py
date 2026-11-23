from pydantic_settings import BaseSettings
from pydantic import Field


class Settings(BaseSettings):
    """Application settings loaded from environment variables."""

    # ── Application ──
    APP_NAME: str = Field(default="PFA2-InvoiceScanner")
    APP_ENV: str = Field(default="development")
    DEBUG: bool = Field(default=True)

    # ── Server ──
    HOST: str = Field(default="0.0.0.0")  # nosec B104
    PORT: int = Field(default=8000)

    # ── PostgreSQL ──
    POSTGRES_USER: str = Field(default="pfa2user")
    POSTGRES_PASSWORD: str = Field(default="pfa2password")
    POSTGRES_DB: str = Field(default="pfa2db")
    POSTGRES_HOST: str = Field(default="db")
    POSTGRES_PORT: int = Field(default=5432)
    DATABASE_URL: str = Field(
        default="postgresql+asyncpg://pfa2user:pfa2password@db:5432/pfa2db"
    )

    # ── JWT ──
    JWT_SECRET_KEY: str = Field(default="change-me-in-production")
    JWT_ALGORITHM: str = Field(default="HS256")
    ACCESS_TOKEN_EXPIRE_MINUTES: int = Field(default=15)
    REFRESH_TOKEN_EXPIRE_DAYS: int = Field(default=7)

    # ── Firebase ──
    FIREBASE_CREDENTIALS_PATH: str = Field(default="./firebase-service-account.json")
    FIREBASE_STORAGE_BUCKET: str = Field(default="")

    # ── LangChain & Groq ──
    GROQ_API_KEY: str = Field(default="")
    # Groq retires models often; check `GET /openai/v1/models` before changing.
    # Must support tool calling (the extraction uses structured output).
    LLM_MODEL: str = Field(default="openai/gpt-oss-120b")

    # ── File Upload ──
    MAX_FILE_SIZE_MB: int = Field(default=10)
    MAX_FILE_SIZE_BYTES: int = Field(default=10 * 1024 * 1024)
    ALLOWED_MIME_TYPES: list[str] = Field(
        default=[
            "image/jpeg",
            "image/png",
            "application/pdf",
        ]
    )
    ALLOWED_EXTENSIONS: list[str] = Field(default=[".jpg", ".jpeg", ".png", ".pdf"])

    model_config = {
        "env_file": ".env",
        "env_file_encoding": "utf-8",
        "case_sensitive": True,
        "extra": "ignore",
    }


# ── Create a singleton instance ──
settings = Settings()
