from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.exc import OperationalError
from typing import Optional
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials

from app.database import get_db
from app.models.user import User
from app.schemas.user import (
    UserCreate, 
    RegisterResponse, 
    UserLogin, 
    TokenResponse,
    RefreshTokenRequest,
    RefreshTokenResponse,
    LogoutResponse, 
    UserResponse,
    UserUpdate,
)
from app.services.user_service import authenticate_user, get_user_by_email, create_user, authenticate_user
from app.services.user_service import authenticate_user, get_user_by_email, create_user
from app.utils.jwt import create_access_token, create_refresh_token, verify_refresh_token, verify_access_token
from app.utils.logger import logger
from app.dependencies.auth import get_current_user

router = APIRouter()
security = HTTPBearer(auto_error=False)  # For token extraction in logout endpoint

@router.post(
    "/register",
    response_model=RegisterResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Create a new user account",
    responses={
        409: {"description": "Email already registered"},
        422: {"description": "Validation error"},
        503: {"description": "Database unavailable"},
    },
)
async def register(
    user_data: UserCreate,
    db: AsyncSession = Depends(get_db),
):
    try:
        existing_user = await get_user_by_email(db, user_data.email)
        if existing_user:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Email already registered",
            )
        
        new_user = await create_user(db, user_data)
        return RegisterResponse(
            user_id=new_user.id,
            email=new_user.email,
            first_name=new_user.first_name,
            last_name=new_user.last_name,
            message="Registration successful",
        )
    except HTTPException:
        raise
    except OperationalError as e:
        logger.error("❌ Database connection failed during registration: %s", str(e))
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="An unexpected error occurred. Please try again.",
        )
    
@router.post(
    "/login",
    response_model=TokenResponse,
    status_code=status.HTTP_200_OK,
    summary="Authenticate user and return JWT tokens",
    responses={
        200: {"description": "Login successful — tokens returned"},
        401: {"description": "Invalid email or password"},
        503: {"description": "Service temporarily unavailable"},
    },
)
async def login(
    user_data: UserLogin,
    db: AsyncSession = Depends(get_db),
):
    """
    Authenticate a user with email and password.

    - Returns access token (15 min) and refresh token (7 days).
    - Returns generic 401 for both wrong email and wrong password (prevents enumeration).
    """
    try:
        # Authenticate user
        user = await authenticate_user(db, user_data.email, user_data.password)

        if user is None:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid email or password",
                headers={"WWW-Authenticate": "Bearer"},
            )

        # Generate tokens
        access_token = create_access_token(
            user_id=str(user.id),
            role=user.role,
        )
        refresh_token = create_refresh_token(
            user_id=str(user.id),
            role=user.role,
        )

        logger.info("🔑 Tokens issued for user: %s", user.email)

        return TokenResponse(
            access_token=access_token,
            refresh_token=refresh_token,
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error("❌ Login failed: %s", str(e))
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Service temporarily unavailable",
        )

# ── POST /refresh ──
@router.post(
    "/refresh",
    response_model=RefreshTokenResponse,
    status_code=status.HTTP_200_OK,
    summary="Refresh access token using a valid refresh token",
    responses={
        200: {"description": "New access token issued"},
        401: {"description": "Invalid or expired refresh token"},
        503: {"description": "Service temporarily unavailable"},
    },
)
async def refresh_token(
    token_data: RefreshTokenRequest,
    db: AsyncSession = Depends(get_db),
):
    """
    Issue a new access token using a valid refresh token.

    - Validates the refresh token signature and expiry.
    - Rejects access tokens used as refresh tokens.
    - Verifies the user still exists and is active.
    - Returns a new access token (15 min).
    """
    try:
        # Decode and verify it's a refresh token
        try:
            payload = verify_refresh_token(token_data.refresh_token)
        except ValueError as e:
            logger.debug("🔒 Refresh rejected: %s", str(e))
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid or expired refresh token",
                headers={"WWW-Authenticate": "Bearer"},
            )

        # Extract user info from token
        user_id = payload.get("sub")
        
        # Verify user still exists and is active

        result = await db.execute(select(User).where(User.id == user_id))
        user = result.scalar_one_or_none()

        if user is None:
            logger.debug("🔒 Refresh rejected: user %s not found", user_id)
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid or expired refresh token",
                headers={"WWW-Authenticate": "Bearer"},
            )

        if not user.is_active:
            logger.debug("🔒 Refresh rejected: user %s is inactive", user_id)
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid or expired refresh token",
                headers={"WWW-Authenticate": "Bearer"},
            )

        # Generate new access token
        new_access_token = create_access_token(
            user_id=str(user.id),
            role=user.role,
        )

        logger.info("🔑 Access token refreshed for user: %s", user.email)

        return RefreshTokenResponse(
            access_token=new_access_token,
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error("❌ Token refresh failed: %s", str(e))
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Service temporarily unavailable",
        )
    
# ── POST /logout ──
@router.post(
    "/logout",
    response_model=LogoutResponse,
    status_code=status.HTTP_200_OK,
    summary="Invalidate current session (stateless logout)",
    responses={
        200: {"description": "Logged out successfully"},
        401: {"description": "Missing or invalid token"},
    },
)
async def logout(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(security),
):
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired token",
            headers={"WWW-Authenticate": "Bearer"},
        )

    token = credentials.credentials
    try:
        verify_access_token(token)
    except ValueError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired token",
            headers={"WWW-Authenticate": "Bearer"},
        )

    return LogoutResponse(message="Logged out successfully")


@router.get(
    "/me",
    response_model=UserResponse,
    status_code=status.HTTP_200_OK,
    summary="Get current authenticated user",
    responses={
        200: {"description": "Current user data returned"},
        401: {"description": "Invalid or expired token"},
    },
)
async def me(current_user: User = Depends(get_current_user)):
    """Retrieve current user profile information (Task: SCRUM-47)."""
    return current_user

@router.put(
    "/me",
    response_model=UserResponse,
    status_code=status.HTTP_200_OK,
    summary="Update current authenticated user profile",
    responses={
        200: {"description": "Profile updated successfully"},
        401: {"description": "Invalid or expired token"},
        500: {"description": "Failed to update profile"},
    },
)
async def update_profile(
    update_data: UserUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Update current user profile information (Task: SCRUM-47)."""

    if update_data.first_name is not None:
        current_user.first_name = update_data.first_name
    if update_data.last_name is not None:
        current_user.last_name = update_data.last_name

    try:
        db.add(current_user)
        await db.commit()
        await db.refresh(current_user)
        logger.info("👤 Profile updated for user: %s", current_user.email)
        return current_user
    except Exception as e:
        await db.rollback()
        logger.error("❌ Failed to update profile: %s", str(e))
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to update profile. Please try again."
        )