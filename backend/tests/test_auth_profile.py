"""
Tests for the GET /auth/me and PUT /auth/me endpoints.

Validates profile retrieval, profile updates (full and partial),
unauthorized access handling, and database error rollbacks.
"""

import pytest
import uuid
from datetime import datetime, timezone
from unittest.mock import AsyncMock, MagicMock, patch
from fastapi.testclient import TestClient

from app.main import app
from app.models.user import User
from app.dependencies.auth import get_current_user
from app.database import get_db

# --- Constants ---
TEST_USER_ID = uuid.uuid4()

# --- Fixtures ---


@pytest.fixture
def test_user():
    """Fixture for a test user model."""
    return User(
        id=TEST_USER_ID,
        email="test@example.com",
        first_name="John",
        last_name="Doe",
        role="user",
        is_active=True,
        created_at=datetime.now(timezone.utc),
        updated_at=datetime.now(timezone.utc),
    )


@pytest.fixture
def mock_db_session():
    """Fixture to mock the AsyncSession."""
    # Use MagicMock for sync methods like .add()
    session = MagicMock()
    # Explicitly use AsyncMock for async methods
    session.commit = AsyncMock()
    session.refresh = AsyncMock()
    session.rollback = AsyncMock()
    return session


@pytest.fixture
def client(test_user, mock_db_session):
    """
    Provides a TestClient with mocked dependencies.
    Handles setup and teardown of dependency overrides.
    """
    original_overrides = app.dependency_overrides.copy()
    app.dependency_overrides[get_current_user] = lambda: test_user
    app.dependency_overrides[get_db] = lambda: mock_db_session

    c = TestClient(app)
    c.headers["Authorization"] = "Bearer faketoken"
    yield c

    app.dependency_overrides = original_overrides


# --- Test Cases: GET /me ---


def test_get_me_success(client, test_user):
    """Test 200 OK: Successfully retrieves current user profile."""
    response = client.get("/api/v1/auth/me")

    assert response.status_code == 200
    data = response.json()
    assert data["id"] == str(test_user.id)
    assert data["email"] == test_user.email
    assert data["first_name"] == test_user.first_name
    assert data["last_name"] == test_user.last_name


def test_get_me_unauthorized():
    """Test 401 Unauthorized: Requesting profile without a valid token."""
    unauth_client = TestClient(app)
    response = unauth_client.get("/api/v1/auth/me")
    assert response.status_code == 401
    assert response.json()["detail"] == "Invalid or expired token"


# --- Test Cases: PUT /me ---


def test_update_profile_success(client, mock_db_session, test_user):
    """Test 200 OK: Successfully updates first_name and last_name."""
    update_data = {"first_name": "Jane", "last_name": "Smith"}
    response = client.put("/api/v1/auth/me", json=update_data)

    assert response.status_code == 200
    data = response.json()
    assert data["first_name"] == "Jane"
    assert data["last_name"] == "Smith"

    # Verify DB interactions
    mock_db_session.add.assert_called_once_with(test_user)
    mock_db_session.commit.assert_called_once()
    mock_db_session.refresh.assert_called_once_with(test_user)


def test_update_profile_partial(client, mock_db_session, test_user):
    """Test 200 OK: Successfully updates only one field."""
    update_data = {"first_name": "Jane"}  # Omitting last_name
    response = client.put("/api/v1/auth/me", json=update_data)

    assert response.status_code == 200
    data = response.json()
    assert data["first_name"] == "Jane"
    assert data["last_name"] == "Doe"  # Original last name remains


def test_update_profile_db_failure_rollback(client, mock_db_session, test_user):
    """Test 500: Fails gracefully and rolls back if DB commit fails."""
    mock_db_session.commit.side_effect = Exception("DB Connection Lost")
    response = client.put("/api/v1/auth/me", json={"first_name": "Jane"})

    assert response.status_code == 500
    mock_db_session.rollback.assert_called_once()


# --- Test Cases: Avatar Upload (POST /me/avatar) ---


def test_upload_avatar_jpeg_success(client, mock_db_session, test_user):
    """Test 200 OK: Successfully uploads JPEG avatar."""
    # Minimal valid JPEG data (1x1 pixel)
    jpeg_data = bytes([
        0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01,
        0x01, 0x01, 0x00, 0x48, 0x00, 0x48, 0x00, 0x00, 0xFF, 0xD9
    ])
    
    with patch('app.routers.auth.AvatarStorageService') as mock_avatar_service:
        mock_service_instance = mock_avatar_service.return_value
        mock_service_instance.upload_avatar.return_value = "https://firebasestorage.googleapis.com/v0/b/my-project-invoices/o/avatars%2F{user_id}.jpg?alt=media"
        
        # Upload as multipart form-data
        response = client.post(
            "/api/v1/auth/me/avatar",
            files={"avatar_file": ("avatar.jpg", jpeg_data, "image/jpeg")},
        )
        
        assert response.status_code == 200
        data = response.json()
        assert data["email"] == test_user.email
        
        # Verify avatar was uploaded to Firebase
        mock_service_instance.upload_avatar.assert_called_once()


def test_upload_avatar_png_success(client, mock_db_session, test_user):
    """Test 200 OK: Successfully uploads PNG avatar."""
    # Minimal valid PNG data
    png_data = bytes([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
        0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53, 0xDE, 0xFF, 0xD9
    ])
    
    with patch('app.routers.auth.AvatarStorageService') as mock_avatar_service:
        mock_service_instance = mock_avatar_service.return_value
        mock_service_instance.upload_avatar.return_value = "https://firebasestorage.googleapis.com/v0/b/my-project-invoices/o/avatars%2F{user_id}.png?alt=media"
        
        response = client.post(
            "/api/v1/auth/me/avatar",
            files={"avatar_file": ("avatar.png", png_data, "image/png")},
        )
        
        assert response.status_code == 200
        data = response.json()
        assert data["email"] == test_user.email


def test_upload_avatar_invalid_format(client):
    """Test 415 Unsupported Media Type: Invalid image format."""
    response = client.post(
        "/api/v1/auth/me/avatar",
        files={"avatar_file": ("invalid.txt", b"not an image", "text/plain")},
    )
    
    assert response.status_code == 415
    assert "Only JPEG and PNG images are supported" in response.json()["detail"]


def test_upload_avatar_unauthorized():
    """Test 401 Unauthorized: Avatar upload without token."""
    # Create a fresh TestClient without the authenticated dependencies
    # by not using the client fixture
    from fastapi.testclient import TestClient
    
    test_client = TestClient(app)
    response = test_client.post(
        "/api/v1/auth/me/avatar",
        files={"avatar_file": ("avatar.jpg", b"fake", "image/jpeg")},
    )
    
    # Should be 401 when no auth token is provided
    assert response.status_code == 401
