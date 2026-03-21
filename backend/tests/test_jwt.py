"""
Unit tests for JWT generation and validation utilities.
"""

import pytest
from datetime import datetime, timedelta, timezone
from jose import jwt

from app.utils.jwt import (
    create_access_token,
    create_refresh_token,
    decode_token,
    verify_access_token,
    verify_refresh_token,
    ACCESS_TOKEN_TYPE,
    REFRESH_TOKEN_TYPE,
)
from app.config import settings


# ── Test Data ──
TEST_USER_ID = "550e8400-e29b-41d4-a716-446655440000"
TEST_ROLE = "user"


# ═══════════════════════════════════════════
# Access Token Creation
# ═══════════════════════════════════════════


class TestCreateAccessToken:

    def test_returns_string(self):
        """Access token should be a non-empty string."""
        token = create_access_token(TEST_USER_ID, TEST_ROLE)
        assert isinstance(token, str)
        assert len(token) > 0

    def test_contains_correct_claims(self):
        """Access token payload should have sub, role, type, iat, exp."""
        token = create_access_token(TEST_USER_ID, TEST_ROLE)
        payload = jwt.decode(
            token,
            settings.JWT_SECRET_KEY,
            algorithms=[settings.JWT_ALGORITHM],
        )

        assert payload["sub"] == TEST_USER_ID
        assert payload["role"] == TEST_ROLE
        assert payload["type"] == ACCESS_TOKEN_TYPE
        assert "iat" in payload
        assert "exp" in payload

    def test_expires_in_configured_minutes(self):
        """Access token should expire after ACCESS_TOKEN_EXPIRE_MINUTES."""
        token = create_access_token(TEST_USER_ID, TEST_ROLE)
        payload = jwt.decode(
            token,
            settings.JWT_SECRET_KEY,
            algorithms=[settings.JWT_ALGORITHM],
        )

        exp = datetime.fromtimestamp(payload["exp"], tz=timezone.utc)
        iat = datetime.fromtimestamp(payload["iat"], tz=timezone.utc)
        diff = exp - iat

        assert diff == timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)

    def test_default_role_is_user(self):
        """Default role should be 'user'."""
        token = create_access_token(TEST_USER_ID)
        payload = jwt.decode(
            token,
            settings.JWT_SECRET_KEY,
            algorithms=[settings.JWT_ALGORITHM],
        )
        assert payload["role"] == "user"

    def test_admin_role(self):
        """Admin role should be stored in token."""
        token = create_access_token(TEST_USER_ID, role="admin")
        payload = jwt.decode(
            token,
            settings.JWT_SECRET_KEY,
            algorithms=[settings.JWT_ALGORITHM],
        )
        assert payload["role"] == "admin"


# ═══════════════════════════════════════════
# Refresh Token Creation
# ═══════════════════════════════════════════


class TestCreateRefreshToken:

    def test_returns_string(self):
        """Refresh token should be a non-empty string."""
        token = create_refresh_token(TEST_USER_ID, TEST_ROLE)
        assert isinstance(token, str)
        assert len(token) > 0

    def test_contains_correct_claims(self):
        """Refresh token payload should have sub, role, type, iat, exp."""
        token = create_refresh_token(TEST_USER_ID, TEST_ROLE)
        payload = jwt.decode(
            token,
            settings.JWT_SECRET_KEY,
            algorithms=[settings.JWT_ALGORITHM],
        )

        assert payload["sub"] == TEST_USER_ID
        assert payload["role"] == TEST_ROLE
        assert payload["type"] == REFRESH_TOKEN_TYPE
        assert "iat" in payload
        assert "exp" in payload

    def test_expires_in_configured_days(self):
        """Refresh token should expire after REFRESH_TOKEN_EXPIRE_DAYS."""
        token = create_refresh_token(TEST_USER_ID, TEST_ROLE)
        payload = jwt.decode(
            token,
            settings.JWT_SECRET_KEY,
            algorithms=[settings.JWT_ALGORITHM],
        )

        exp = datetime.fromtimestamp(payload["exp"], tz=timezone.utc)
        iat = datetime.fromtimestamp(payload["iat"], tz=timezone.utc)
        diff = exp - iat

        assert diff == timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS)

    def test_type_is_refresh(self):
        """Token type should be 'refresh'."""
        token = create_refresh_token(TEST_USER_ID, TEST_ROLE)
        payload = jwt.decode(
            token,
            settings.JWT_SECRET_KEY,
            algorithms=[settings.JWT_ALGORITHM],
        )
        assert payload["type"] == REFRESH_TOKEN_TYPE


# ═══════════════════════════════════════════
# Token Decoding
# ═══════════════════════════════════════════


class TestDecodeToken:

    def test_decode_valid_access_token(self):
        """Should decode a valid access token successfully."""
        token = create_access_token(TEST_USER_ID, TEST_ROLE)
        payload = decode_token(token)

        assert payload["sub"] == TEST_USER_ID
        assert payload["role"] == TEST_ROLE
        assert payload["type"] == ACCESS_TOKEN_TYPE

    def test_decode_valid_refresh_token(self):
        """Should decode a valid refresh token successfully."""
        token = create_refresh_token(TEST_USER_ID, TEST_ROLE)
        payload = decode_token(token)

        assert payload["sub"] == TEST_USER_ID
        assert payload["role"] == TEST_ROLE
        assert payload["type"] == REFRESH_TOKEN_TYPE

    def test_expired_token_raises_error(self):
        """Should raise ValueError for an expired token."""
        expired_payload = {
            "sub": TEST_USER_ID,
            "role": TEST_ROLE,
            "type": ACCESS_TOKEN_TYPE,
            "iat": datetime.now(timezone.utc) - timedelta(hours=2),
            "exp": datetime.now(timezone.utc) - timedelta(hours=1),
        }
        token = jwt.encode(
            expired_payload,
            settings.JWT_SECRET_KEY,
            algorithm=settings.JWT_ALGORITHM,
        )

        with pytest.raises(ValueError, match="Token has expired"):
            decode_token(token)

    def test_invalid_signature_raises_error(self):
        """Should raise ValueError for token signed with wrong secret."""
        token = jwt.encode(
            {
                "sub": TEST_USER_ID,
                "role": TEST_ROLE,
                "type": ACCESS_TOKEN_TYPE,
                "exp": datetime.now(timezone.utc) + timedelta(hours=1),
            },
            "wrong-secret-key",
            algorithm=settings.JWT_ALGORITHM,
        )

        with pytest.raises(ValueError, match="Invalid token"):
            decode_token(token)

    def test_malformed_token_raises_error(self):
        """Should raise ValueError for a malformed token string."""
        with pytest.raises(ValueError, match="Invalid token"):
            decode_token("not.a.valid.token")

    def test_empty_token_raises_error(self):
        """Should raise ValueError for an empty token."""
        with pytest.raises(ValueError, match="Invalid token"):
            decode_token("")

    def test_missing_sub_raises_error(self):
        """Should raise ValueError if 'sub' claim is missing."""
        payload = {
            "role": TEST_ROLE,
            "type": ACCESS_TOKEN_TYPE,
            "exp": datetime.now(timezone.utc) + timedelta(hours=1),
        }
        token = jwt.encode(
            payload,
            settings.JWT_SECRET_KEY,
            algorithm=settings.JWT_ALGORITHM,
        )

        with pytest.raises(ValueError, match="Token missing 'sub' claim"):
            decode_token(token)

    def test_missing_role_raises_error(self):
        """Should raise ValueError if 'role' claim is missing."""
        payload = {
            "sub": TEST_USER_ID,
            "type": ACCESS_TOKEN_TYPE,
            "exp": datetime.now(timezone.utc) + timedelta(hours=1),
        }
        token = jwt.encode(
            payload,
            settings.JWT_SECRET_KEY,
            algorithm=settings.JWT_ALGORITHM,
        )

        with pytest.raises(ValueError, match="Token missing 'role' claim"):
            decode_token(token)

    def test_invalid_type_raises_error(self):
        """Should raise ValueError if token type is invalid."""
        payload = {
            "sub": TEST_USER_ID,
            "role": TEST_ROLE,
            "type": "unknown",
            "exp": datetime.now(timezone.utc) + timedelta(hours=1),
        }
        token = jwt.encode(
            payload,
            settings.JWT_SECRET_KEY,
            algorithm=settings.JWT_ALGORITHM,
        )

        with pytest.raises(ValueError, match="Invalid token type"):
            decode_token(token)


# ═══════════════════════════════════════════
# Verify Access Token
# ═══════════════════════════════════════════


class TestVerifyAccessToken:

    def test_valid_access_token(self):
        """Should return payload for a valid access token."""
        token = create_access_token(TEST_USER_ID, TEST_ROLE)
        payload = verify_access_token(token)
        assert payload["type"] == ACCESS_TOKEN_TYPE

    def test_refresh_token_rejected(self):
        """Should reject a refresh token when access token is expected."""
        token = create_refresh_token(TEST_USER_ID, TEST_ROLE)
        with pytest.raises(ValueError, match="Expected access token"):
            verify_access_token(token)


# ═══════════════════════════════════════════
# Verify Refresh Token
# ═══════════════════════════════════════════


class TestVerifyRefreshToken:

    def test_valid_refresh_token(self):
        """Should return payload for a valid refresh token."""
        token = create_refresh_token(TEST_USER_ID, TEST_ROLE)
        payload = verify_refresh_token(token)
        assert payload["type"] == REFRESH_TOKEN_TYPE

    def test_access_token_rejected(self):
        """Should reject an access token when refresh token is expected."""
        token = create_access_token(TEST_USER_ID, TEST_ROLE)
        with pytest.raises(ValueError, match="Expected refresh token"):
            verify_refresh_token(token)
