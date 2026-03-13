from typing import Optional

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.user import User
from app.schemas.user import UserCreate
from app.utils.password import hash_password, verify_password
from app.utils.logger import logger


async def get_user_by_email(db: AsyncSession, email: str) -> User | None:
    query = select(User).where(User.email == email.lower().strip())
    result = await db.execute(query)
    return result.scalar_one_or_none()

async def create_user(db: AsyncSession, user_data: UserCreate) -> User:
    hashed_pwd = hash_password(user_data.password)

    new_user = User(
        email=user_data.email.lower().strip(),
        hashed_password=hashed_pwd,
        first_name=user_data.first_name.strip(),
        last_name=user_data.last_name.strip(),
        role="user",
        is_active=True,
    )

    db.add(new_user)
    await db.flush()
    await db.refresh(new_user)

    logger.info("✅ User created: %s (id=%s)", new_user.email, new_user.id)
    return new_user

async def authenticate_user(
        db: AsyncSession, 
        email: str, 
        password: str) -> Optional[User]:
    user = await get_user_by_email(db, email)
    if user is None:
        logger.debug("🔍 Authentication failed: user not found for email %s", email)
        return None
    if not verify_password(password, user.hashed_password):
        logger.debug("🔒 Authentication failed: wrong password — %s", email)
        return None
    if not user.is_active:
        logger.debug("🚫 Authentication failed: inactive user — %s", email)
        return None
    logger.info("✅ Authentication successful for user: %s", email)
    return user