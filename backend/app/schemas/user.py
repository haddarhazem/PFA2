import re
import uuid
from datetime import datetime
from typing import Optional

from pydantic import BaseModel, EmailStr, Field, ConfigDict, field_validator


# ── Request: Register ──
class UserCreate(BaseModel):
    """Schema for user registration request."""

    email: EmailStr
    password: str = Field(
        ...,
        min_length=8,
        max_length=128,
        description="Password must be at least 8 characters",
        examples=["MyStr0ngP@ss!"],
    )
    first_name: str = Field(
        ...,
        min_length=2,
        max_length=100,
        examples=["John"],
        description="First name, 2-100 characters",
    )
    last_name: str = Field(
        ...,
        min_length=2,
        max_length=100,
        examples=["Doe"],
        description="Last name, 2-100 characters",
    )

    # ── Validators ──
    @field_validator("first_name", "last_name")
    @classmethod
    def validate_name(cls, v: str, info) -> str:
        """trim whitespace and validate length."""
        v = v.strip()
        if len(v) < 2:
            raise ValueError(f"{info.field_name} must be at least 2 characters")
        return v

    @field_validator("email")
    @classmethod
    def validate_email(cls, v: str) -> str:
        return v.strip().lower()

    @field_validator("password")
    @classmethod
    def validate_password(cls, v: str) -> str:
        if not re.search(r"[A-Z]", v):
            raise ValueError(
                "Password must contain at least 8 characters, one uppercase, "
                "one lowercase, one digit, and one special character"
            )
        if not re.search(r"[a-z]", v):
            raise ValueError(
                "Password must contain at least 8 characters, one uppercase, "
                "one lowercase, one digit, and one special character"
            )
        if not re.search(r"\d", v):
            raise ValueError(
                "Password must contain at least 8 characters, one uppercase, "
                "one lowercase, one digit, and one special character"
            )
        if not re.search(r"[!@#$%^&*(),.?\":{}|<>]", v):
            raise ValueError(
                "Password must contain at least 8 characters, one uppercase, "
                "one lowercase, one digit, and one special character"
            )
        return v


# ── Request: Login ──
class UserLogin(BaseModel):
    """Schema for user login request."""

    email: EmailStr
    password: str = Field(..., min_length=1)

    @field_validator("email")
    @classmethod
    def validate_email(cls, v: str) -> str:
        return v.strip().lower()


# ── Request: Update Profile ──
class UserUpdate(BaseModel):
    """Schema for updating user profile."""

    first_name: Optional[str] = Field(None, min_length=1, max_length=100)
    last_name: Optional[str] = Field(None, min_length=1, max_length=100)
    email: Optional[EmailStr] = Field(None, description="Email address")
    avatar_base64: Optional[str] = Field(None, description="Base64 encoded avatar image")

    @field_validator("email")
    @classmethod
    def validate_email(cls, v: Optional[str]) -> Optional[str]:
        if v is not None:
            return v.strip().lower()
        return v


# ── Response: Register Success ──
class RegisterResponse(BaseModel):
    """Schema for registration response."""

    user_id: uuid.UUID
    email: str
    first_name: str
    last_name: str
    message: str = "Registration successful"

    model_config = ConfigDict(from_attributes=True)


# ── Response: User Info (returned by API) ──
class UserResponse(BaseModel):
    """Schema for user data returned in API responses."""

    id: uuid.UUID
    email: str
    first_name: str
    last_name: str
    role: str
    is_active: bool
    created_at: datetime
    updated_at: datetime
    avatar_url: Optional[str] = None
    last_login_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


# ── Response: Token ──
class TokenResponse(BaseModel):
    """Schema for JWT token response."""

    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    message: str = "Login successful"

    model_config = ConfigDict(
        json_schema_extra={
            "exemple": {
                "access_token": "eyJhbGciOiJIUzI1NiIs...",
                "refresh_token": "eyJhbGciOiJIUzI1NiIs...",
                "token_type": "bearer",
                "message": "Login successful",
            }
        }
    )


# ── Internal: Token Payload ──
class TokenPayload(BaseModel):
    """Schema for decoded JWT token data."""

    sub: str  # user id
    exp: datetime
    role: str


# ── Request: Refresh Token ──
class RefreshTokenRequest(BaseModel):
    """Schema for refresh token request."""

    refresh_token: str = Field(..., min_length=1)

    model_config = ConfigDict(
        json_schema_extra={"example": {"refresh_token": "eyJhbGciOiJIUzI1NiIs..."}}
    )


# ── Response: Refresh Token Success ──
class RefreshTokenResponse(BaseModel):
    """Schema for refresh token response with new access token."""

    access_token: str
    token_type: str = "bearer"
    message: str = "Token refreshed successfully"

    model_config = ConfigDict(
        json_schema_extra={
            "example": {
                "access_token": "eyJhbGciOiJIUzI1NiIs...",
                "token_type": "bearer",
                "message": "Token refreshed successfully",
            }
        }
    )


class LogoutResponse(BaseModel):
    message: str = "Logged out successfully"

    model_config = ConfigDict(
        json_schema_extra={"example": {"message": "Logged out successfully"}}
    )


# ── Request: Change Password ──
class ChangePasswordRequest(BaseModel):
    """Schema for password change request."""

    current_password: str = Field(
        ...,
        min_length=1,
        description="Current password for verification",
    )
    new_password: str = Field(
        ...,
        min_length=8,
        max_length=128,
        description="New password (must satisfy strength requirements)",
    )

    @field_validator("new_password")
    @classmethod
    def validate_password(cls, v: str) -> str:
        """Validate new password has required complexity."""
        if not re.search(r"[A-Z]", v):
            raise ValueError(
                "Password must contain at least one uppercase letter"
            )
        if not re.search(r"[a-z]", v):
            raise ValueError(
                "Password must contain at least one lowercase letter"
            )
        if not re.search(r"\d", v):
            raise ValueError("Password must contain at least one digit")
        if not re.search(r"[!@#$%^&*(),.?\":{}|<>]", v):
            raise ValueError(
                "Password must contain at least one special character"
            )
        return v


# ── Response: User Statistics ──
class UserStats(BaseModel):
    """Schema for user statistics data."""

    total_invoices: int = Field(..., ge=0, description="Total invoices created")
    total_expenses: float = Field(
        ..., ge=0, description="Sum of all invoice amounts"
    )
    account_age_days: int = Field(
        ..., ge=0, description="Days since account creation"
    )
    last_login: Optional[datetime] = Field(
        None, description="Last successful login timestamp"
    )

    model_config = ConfigDict(
        json_schema_extra={
            "example": {
                "total_invoices": 42,
                "total_expenses": 5234.50,
                "account_age_days": 95,
                "last_login": "2026-04-19T14:30:00Z",
            }
        }
    )


# ── Request: Delete Account ──
class DeleteAccountRequest(BaseModel):
    """Schema for account deletion request (requires password verification)."""

    password: str = Field(..., min_length=1, description="Password for verification")
