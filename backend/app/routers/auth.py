from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.exc import OperationalError

from app.database import get_db
from app.schemas.user import (UserCreate, 
    RegisterResponse, 
    UserLogin, 
    TokenResponse,
)
from app.schemas.user import UserCreate, RegisterResponse
from app.services.user_service import authenticate_user, get_user_by_email, create_user
from app.utils.jwt import create_access_token, create_refresh_token
from app.utils.logger import logger

router = APIRouter()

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
            status_code=status.HTTP_500_INTERNAL_Server_ERROR,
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
