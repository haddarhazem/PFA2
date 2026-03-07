from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.exc import OperationalError

from app.database import get_db
from app.schemas.user import UserCreate, RegisterResponse
from app.services.user_service import get_user_by_email, create_user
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