"""
Tests for the DELETE /invoices/{id} endpoint.

Validates success, auth, ownership, and partial/critical failure scenarios.
"""

import pytest
from fastapi.testclient import TestClient
from unittest.mock import MagicMock
import uuid

# This assumes a main.py or similar exists at the root of the app
from app.main import app
from app.models.user import User
from app.dependencies.auth import get_current_user
from app.routers.invoices import get_firestore_service, get_storage_service

# --- Constants ---
TEST_USER_ID = uuid.uuid4()
TEST_INVOICE_ID = "abc123def456"
TEST_STORAGE_PATH = f"invoices/{TEST_USER_ID}/{TEST_INVOICE_ID}/test.pdf"

# --- Fixtures ---


@pytest.fixture
def test_user():
    """Fixture for a test user model."""
    return User(id=TEST_USER_ID, email="test@example.com", is_active=True)


@pytest.fixture
def mock_firestore_service():
    """Fixture to mock the FirestoreService with default success values."""
    mock = MagicMock()
    mock.get_invoice.return_value = {
        "user_id": str(TEST_USER_ID),
        "storage_path": TEST_STORAGE_PATH,
    }
    mock.delete_invoice.return_value = True
    return mock


@pytest.fixture
def mock_storage_service():
    """Fixture to mock the FirebaseStorageService with default success values."""
    mock = MagicMock()
    mock.delete_invoice.return_value = True
    return mock


@pytest.fixture
def client(test_user, mock_firestore_service, mock_storage_service):
    """
    Provides a TestClient with mocked dependencies and an authenticated user.
    This handles setup and teardown of dependency overrides.
    """
    original_overrides = app.dependency_overrides.copy()
    app.dependency_overrides[get_current_user] = lambda: test_user
    app.dependency_overrides[get_firestore_service] = lambda: mock_firestore_service
    app.dependency_overrides[get_storage_service] = lambda: mock_storage_service

    c = TestClient(app)
    c.headers["Authorization"] = "Bearer faketoken"
    yield c

    app.dependency_overrides = original_overrides


# --- Test Cases ---


def test_delete_invoice_success(client, mock_firestore_service, mock_storage_service):
    """Test 200 OK: Successful deletion of an owned invoice."""
    response = client.delete(f"/api/v1/invoices/{TEST_INVOICE_ID}")

    assert response.status_code == 200
    assert response.json() == {"message": "Invoice deleted successfully"}

    mock_firestore_service.get_invoice.assert_called_once_with(
        TEST_INVOICE_ID, str(TEST_USER_ID)
    )
    mock_storage_service.delete_invoice.assert_called_once_with(TEST_STORAGE_PATH)
    mock_firestore_service.delete_invoice.assert_called_once_with(
        TEST_INVOICE_ID, str(TEST_USER_ID)
    )


def test_delete_invoice_unauthorized():
    """Test 401 Unauthorized: Request without a valid token."""
    unauth_client = TestClient(app)
    response = unauth_client.delete(f"/api/v1/invoices/{TEST_INVOICE_ID}")
    assert response.status_code == 401
    assert response.json()["detail"] == "Invalid or expired token"


def test_delete_invoice_not_found_or_not_owned(
    client, mock_firestore_service, mock_storage_service
):
    """Test 404 Not Found: Invoice ID does not exist or is not owned by the user."""
    mock_firestore_service.get_invoice.return_value = None

    response = client.delete(f"/api/v1/invoices/{TEST_INVOICE_ID}")

    assert response.status_code == 404
    assert response.json() == {"detail": "Invoice not found"}

    mock_firestore_service.get_invoice.assert_called_once_with(
        TEST_INVOICE_ID, str(TEST_USER_ID)
    )
    mock_storage_service.delete_invoice.assert_not_called()
    mock_firestore_service.delete_invoice.assert_not_called()


def test_delete_invoice_storage_failure_proceeds(
    client, mock_firestore_service, mock_storage_service
):
    """Test 200 OK (Partial Failure): Storage deletion fails, but Firestore deletion proceeds."""

    def raise_exception(*args, **kwargs):
        raise Exception("Connection timed out")

    mock_storage_service.delete_invoice.side_effect = raise_exception

    response = client.delete(f"/api/v1/invoices/{TEST_INVOICE_ID}")

    assert response.status_code == 200
    assert response.json() == {"message": "Invoice deleted successfully"}

    # Verify all steps were still attempted
    mock_firestore_service.get_invoice.assert_called_once_with(
        TEST_INVOICE_ID, str(TEST_USER_ID)
    )
    mock_storage_service.delete_invoice.assert_called_once_with(TEST_STORAGE_PATH)
    mock_firestore_service.delete_invoice.assert_called_once_with(
        TEST_INVOICE_ID, str(TEST_USER_ID)
    )


def test_delete_invoice_firestore_failure_critical(
    client, mock_firestore_service, mock_storage_service
):
    """Test 500: Firestore deletion fails after successful storage deletion."""

    def raise_exception(*args, **kwargs):
        raise Exception("DB write failed")

    mock_firestore_service.delete_invoice.side_effect = raise_exception

    response = client.delete(f"/api/v1/invoices/{TEST_INVOICE_ID}")

    assert response.status_code == 500
    assert response.json() == {"detail": "Delete failed. Please try again."}

    mock_firestore_service.get_invoice.assert_called_once_with(
        TEST_INVOICE_ID, str(TEST_USER_ID)
    )
    mock_storage_service.delete_invoice.assert_called_once_with(TEST_STORAGE_PATH)
    mock_firestore_service.delete_invoice.assert_called_once_with(
        TEST_INVOICE_ID, str(TEST_USER_ID)
    )


def test_delete_invoice_no_storage_path(
    client, mock_firestore_service, mock_storage_service
):
    """Test 200 OK: Invoice doc has no 'storage_path', should skip storage deletion."""
    mock_firestore_service.get_invoice.return_value = {
        "user_id": str(TEST_USER_ID),
        "storage_path": None,
    }

    response = client.delete(f"/api/v1/invoices/{TEST_INVOICE_ID}")

    assert response.status_code == 200
    assert response.json() == {"message": "Invoice deleted successfully"}

    # Verify storage deletion was skipped but firestore deletion was not
    mock_firestore_service.get_invoice.assert_called_once_with(
        TEST_INVOICE_ID, str(TEST_USER_ID)
    )
    mock_storage_service.delete_invoice.assert_not_called()
    mock_firestore_service.delete_invoice.assert_called_once_with(
        TEST_INVOICE_ID, str(TEST_USER_ID)
    )
