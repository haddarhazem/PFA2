import uuid
from datetime import datetime
from typing import Optional

from pydantic import BaseModel, EmailStr, Field, ConfigDict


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
        min_length=1,
        max_length=100,
        examples=["John"],
    )
    last_name: str = Field(
        ...,
        min_length=1,
        max_length=100,
        examples=["Doe"],
    )


# ── Request: Login ──
class UserLogin(BaseModel):
    """Schema for user login request."""

    email: EmailStr
    password: str = Field(..., min_length=1)


# ── Request: Update Profile ──
class UserUpdate(BaseModel):
    """Schema for updating user profile."""

    first_name: Optional[str] = Field(None, min_length=1, max_length=100)
    last_name: Optional[str] = Field(None, min_length=1, max_length=100)
    email: Optional[EmailStr] = None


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

    model_config = ConfigDict(from_attributes=True)


# ── Response: Token ──
class TokenResponse(BaseModel):
    """Schema for JWT token response."""

    access_token: str
    refresh_token: str
    token_type: str = "bearer"


# ── Internal: Token Payload ──
class TokenPayload(BaseModel):
    """Schema for decoded JWT token data."""

    sub: str  # user id
    exp: datetime
    role: str