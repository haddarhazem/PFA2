"""
JWT token generation and validation utilities.

- Access tokens: Short-lived (15 min), used to authenticate API requests.
- Refresh tokens: Long-lived (7 days), used to obtain new access tokens.
- Both are signed with HS256 using a shared secret key.
"""

from datetime import datetime, timedelta, timezone
from typing import Any

# PyJWT (python-jose was dropped: it has unpatched CVEs and no fixed release)
import jwt
from jwt import ExpiredSignatureError, InvalidTokenError

from app.config import settings
from app.utils.logger import logger


# ── Token Types ──
ACCESS_TOKEN_TYPE = "access" # nosec B105
REFRESH_TOKEN_TYPE = "refresh" # nosec B105


def create_access_token(user_id: str, role: str = "user") -> str:
    """
    Generate a short-lived access token.

    Args:
        user_id: The user's UUID as a string.
        role: The user's role (e.g., "user", "admin").

    Returns:
        Encoded JWT string.
    """
    now = datetime.now(timezone.utc)
    expire = now + timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)

    payload = {
        "sub": str(user_id),
        "role": role,
        "type": ACCESS_TOKEN_TYPE,
        "iat": now,
        "exp": expire,
    }

    token = jwt.encode(
        payload,
        settings.JWT_SECRET_KEY,
        algorithm=settings.JWT_ALGORITHM,
    )

    logger.debug("🔑 Access token created for user %s (expires: %s)", user_id, expire)
    return token


def create_refresh_token(user_id: str, role: str = "user") -> str:
    """
    Generate a long-lived refresh token.

    Args:
        user_id: The user's UUID as a string.
        role: The user's role (e.g., "user", "admin").

    Returns:
        Encoded JWT string.
    """
    now = datetime.now(timezone.utc)
    expire = now + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS)

    payload = {
        "sub": str(user_id),
        "role": role,
        "type": REFRESH_TOKEN_TYPE,
        "iat": now,
        "exp": expire,
    }

    token = jwt.encode(
        payload,
        settings.JWT_SECRET_KEY,
        algorithm=settings.JWT_ALGORITHM,
    )

    logger.debug("🔑 Refresh token created for user %s (expires: %s)", user_id, expire)
    return token


def decode_token(token: str) -> dict[str, Any]:
    """
    Decode and validate a JWT token.

    Args:
        token: The encoded JWT string.

    Returns:
        Dictionary with token payload: {sub, role, type, iat, exp}

    Raises:
        ValueError: If the token is expired, invalid, or malformed.
    """
    try:
        payload = jwt.decode(
            token,
            settings.JWT_SECRET_KEY,
            algorithms=[settings.JWT_ALGORITHM],
        )

        # ── Validate required fields ──
        sub = payload.get("sub")
        role = payload.get("role")
        token_type = payload.get("type")

        if not sub:
            raise ValueError("Token missing 'sub' claim")
        if not role:
            raise ValueError("Token missing 'role' claim")
        if token_type not in (ACCESS_TOKEN_TYPE, REFRESH_TOKEN_TYPE):
            raise ValueError(f"Invalid token type: {token_type}")

        return payload

    except ExpiredSignatureError:
        logger.debug("🔒 Token expired")
        raise ValueError("Token has expired")
    except InvalidTokenError as e:
        logger.debug("🔒 Invalid token: %s", str(e))
        raise ValueError(f"Invalid token: {str(e)}")


def verify_access_token(token: str) -> dict[str, Any]:
    """
    Decode a token and verify it is an access token.

    Args:
        token: The encoded JWT string.

    Returns:
        Token payload dictionary.

    Raises:
        ValueError: If token is invalid, expired, or not an access token.
    """
    payload = decode_token(token)

    if payload.get("type") != ACCESS_TOKEN_TYPE:
        raise ValueError("Expected access token, got refresh token")

    return payload


def verify_refresh_token(token: str) -> dict[str, Any]:
    """
    Decode a token and verify it is a refresh token.

    Args:
        token: The encoded JWT string.

    Returns:
        Token payload dictionary.

    Raises:
        ValueError: If token is invalid, expired, or not a refresh token.
    """
    payload = decode_token(token)

    if payload.get("type") != REFRESH_TOKEN_TYPE:
        raise ValueError("Expected refresh token, got access token")

    return payload
