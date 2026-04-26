from fastapi import APIRouter, Depends, HTTPException, status, File, UploadFile
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.exc import OperationalError
from typing import Optional
import asyncio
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
    ChangePasswordRequest,
    UserStats,
    DeleteAccountRequest,
    FCMTokenUpdate,
)
from app.services.user_service import (
    get_user_by_email,
    create_user,
    authenticate_user,
)
from app.services.avatar_service import AvatarStorageService
from app.utils.jwt import (
    create_access_token,
    create_refresh_token,
    verify_refresh_token,
    verify_access_token,
)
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

        # Update last login timestamp
        from datetime import datetime, timezone
        user.last_login_at = datetime.now(timezone.utc)
        db.add(user)
        await db.commit()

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
            detail="Failed to update profile. Please try again.",
        )


# ── POST /me/avatar ──
@router.post(
    "/me/avatar",
    response_model=UserResponse,
    status_code=status.HTTP_200_OK,
    summary="Upload user avatar",
    responses={
        200: {"description": "Avatar uploaded successfully"},
        400: {"description": "Invalid image format or file too large"},
        401: {"description": "Invalid or expired token"},
        415: {"description": "Unsupported media type (only JPEG/PNG)"},
    },
)
async def upload_avatar(
    avatar_file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """
    Upload user avatar (JPEG or PNG format).
    Directly uploads binary file to Firebase Storage.
    Replaces old avatar if one exists.
    """
    try:
        # Validate file type
        allowed_types = {"image/jpeg", "image/png"}
        if avatar_file.content_type not in allowed_types:
            logger.warning("❌ Invalid avatar MIME type: %s for user %s", avatar_file.content_type, current_user.email)
            raise HTTPException(
                status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
                detail=f"Only JPEG and PNG images are supported. Got: {avatar_file.content_type}",
            )

        # Read file data
        image_data = await avatar_file.read()
        logger.info("🎨 Received avatar file for user: %s (size: %d bytes, type: %s)", 
                   current_user.email, len(image_data), avatar_file.content_type)

        # Upload to Firebase Storage
        avatar_service = AvatarStorageService()
        avatar_url = await asyncio.to_thread(
            avatar_service.upload_avatar,
            str(current_user.id),
            image_data
        )

        logger.info("✅ Avatar uploaded to Firebase: %s", avatar_url)
        # Note: Avatar URL is NOT stored in database - constructed dynamically from user_id
        
        return current_user

    except HTTPException:
        raise
    except Exception as e:
        logger.error("❌ Failed to upload avatar: %s", str(e))
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Avatar upload failed: {str(e)}",
        )


# ── PUT /me/change-password ──
@router.put(
    "/me/change-password",
    response_model=dict,
    status_code=status.HTTP_200_OK,
    summary="Change current user's password",
    responses={
        200: {"description": "Password changed successfully"},
        400: {"description": "Current password is incorrect"},
        401: {"description": "Invalid or expired token"},
        422: {"description": "New password does not meet requirements"},
    },
)
async def change_password(
    change_password_data: ChangePasswordRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Change password for currently authenticated user."""
    try:
        # Import password utilities
        from app.utils.password import verify_password, hash_password

        # Verify current password
        if not verify_password(change_password_data.current_password, current_user.hashed_password):
            logger.warning("❌ Password change failed: wrong current password for user %s", current_user.email)
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Current password is incorrect",
            )

        # Hash and update new password
        current_user.hashed_password = hash_password(change_password_data.new_password)

        # Save to database
        db.add(current_user)
        await db.commit()
        await db.refresh(current_user)

        logger.info("🔐 Password changed successfully for user: %s", current_user.email)

        return {"message": "Password changed successfully"}

    except HTTPException:
        raise
    except Exception as e:
        await db.rollback()
        logger.error("❌ Password change failed: %s", str(e))
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to change password. Please try again.",
        )


# ── GET /me/stats ──
@router.get(
    "/me/stats",
    response_model=dict,
    status_code=status.HTTP_200_OK,
    summary="Get current user's statistics",
    responses={
        200: {"description": "User statistics returned"},
        401: {"description": "Invalid or expired token"},
    },
)
async def get_user_stats(
    current_user: User = Depends(get_current_user),
):
    """Get statistics for currently authenticated user (invoices, expenses, etc.)."""
    try:
        from datetime import datetime, timezone
        from google.cloud.firestore_v1 import FieldFilter
        from app.firebase_config import get_firestore

        firestore_db = get_firestore()

        # Query Firestore for all invoices belonging to this user
        invoices_collection = firestore_db.collection("invoices")
        query = invoices_collection.where(
            filter=FieldFilter("user_id", "==", str(current_user.id))
        )

        # Get all documents
        docs = query.stream()
        docs_list = list(docs)

        # Calculate statistics
        total_invoices = len(docs_list)
        total_expenses = 0.0

        # Initialize status counters
        status_counts = {
            "pending": 0,
            "processing": 0,
            "completed": 0,
            "failed": 0,
            "rejected": 0,
            "verified": 0
        }

        for doc in docs_list:
            data = doc.to_dict()
            
            status = data.get("status", "pending").lower()
            if status in status_counts:
                status_counts[status] += 1

            # Extract amount from OCR result if available
            if data.get("ocr_result") and isinstance(data.get("ocr_result"), dict):
                ocr_data = data.get("ocr_result", {})
                if "total_amount" in ocr_data:
                    try:
                        total_expenses += float(ocr_data["total_amount"])
                    except (ValueError, TypeError):
                        pass

        # Calculate account age in days
        account_age_days = (datetime.now(timezone.utc) - current_user.created_at).days

        # Get last login timestamp
        last_login = current_user.last_login_at

        logger.info("📊 Stats retrieved for user: %s", current_user.email)

        return {
            "total_invoices": total_invoices,
            "total_expenses": total_expenses,
            "account_age_days": account_age_days,
            "last_login": last_login,
            "status_breakdown": status_counts
        }

    except Exception as e:
        logger.error("❌ Failed to get user stats: %s", str(e))
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to retrieve statistics. Please try again.",
        )


# ── DELETE /me ──
@router.delete(
    "/me",
    response_model=dict,
    status_code=status.HTTP_200_OK,
    summary="Delete current user account",
    responses={
        200: {"description": "Account deleted successfully"},
        400: {"description": "Password verification failed"},
        401: {"description": "Invalid or expired token"},
    },
)
async def delete_account(
    delete_data: DeleteAccountRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Permanently delete the currently authenticated user's account."""
    try:
        from app.utils.password import verify_password

        # Verify password before deletion
        if not verify_password(delete_data.password, current_user.hashed_password):
            logger.warning("❌ Account deletion refused: wrong password for user %s", current_user.email)
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Password verification failed. Account deletion cancelled.",
            )

        # Mark user as inactive first (soft delete for audit trail)
        current_user.is_active = False
        db.add(current_user)
        await db.commit()

        logger.warning("🗑️  Account deleted for user: %s", current_user.email)

        return {"message": "Account deleted successfully"}

    except HTTPException:
        raise
    except Exception as e:
        await db.rollback()
        logger.error("❌ Account deletion failed: %s", str(e))
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to delete account. Please try again.",
        )


# ── PATCH /me/fcm-token ──
@router.patch(
    "/me/fcm-token",
    response_model=dict,
    status_code=status.HTTP_200_OK,
    summary="Update current user's FCM token",
    responses={
        200: {"description": "FCM token updated successfully"},
        401: {"description": "Invalid or expired token"},
        500: {"description": "Failed to update FCM token"},
    },
)
async def update_fcm_token(
    token_data: FCMTokenUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Register or update the device's FCM token for push notifications."""
    try:
        current_user.fcm_token = token_data.fcm_token
        db.add(current_user)
        await db.commit()
        
        logger.info("📱 FCM token updated for user: %s", current_user.email)
        return {"message": "FCM token updated successfully"}
        
    except Exception as e:
        await db.rollback()
        logger.error("❌ Failed to update FCM token: %s", str(e))
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to update FCM token. Please try again.",
        )
