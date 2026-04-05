"""
Test invoice data corrections (SCRUM-116 + SCRUM-117)
Tests for FirestoreService.update_invoice_data() and PATCH /invoices/{id}/data endpoint
"""

import pytest
from datetime import datetime, timezone
from unittest.mock import MagicMock, patch, AsyncMock
from fastapi.testclient import TestClient

from app.main import app
from app.schemas.invoice import InvoiceDataUpdate, LineItemUpdate
from app.services.firestore_service import FirestoreService
from app.dependencies.auth import get_current_user
from app.models.user import User
from uuid import UUID


client = TestClient(app)


class TestFirestoreServiceUpdateInvoiceData:
    """Test SCRUM-116: FirestoreService.update_invoice_data() method"""

    @patch("app.services.firestore_service.get_firestore")
    def test_update_invoice_data_success(self, mock_firestore):
        """Test successfully updating invoice with user corrections"""
        # Mock Firestore
        mock_db = MagicMock()
        mock_firestore.return_value = mock_db

        mock_doc_ref = MagicMock()
        mock_doc = MagicMock()
        mock_updated_doc = MagicMock()

        mock_doc.exists = True
        mock_doc.to_dict.return_value = {
            "user_id": "user-123",
            "vendor": "OLD VENDOR",
            "invoice_date": "2024-01-01",
            "status": "pending",
        }

        mock_updated_doc.to_dict.return_value = {
            "user_id": "user-123",
            "vendor": "OLD VENDOR",
            "corrected_ocr_data": {
                "vendor": "CORRECTED VENDOR",
                "invoice_date": "2024-01-15",
            },
            "status": "corrected",
            "data_corrected_by": "user-123",
            "data_corrected_at": datetime.now(timezone.utc).isoformat(),
        }

        mock_doc_ref.get.side_effect = [mock_doc, mock_updated_doc]
        mock_db.collection.return_value.document.return_value = mock_doc_ref

        service = FirestoreService()

        corrected_data = {
            "vendor": "CORRECTED VENDOR",
            "invoice_date": "2024-01-15",
        }

        result = service.update_invoice_data("inv-123", "user-123", corrected_data)

        # Verify results
        assert result is not None
        assert result["invoice_id"] == "inv-123"
        assert result["status"] == "corrected"
        assert result["data_corrected_by"] == "user-123"

        # Verify update was called
        mock_doc_ref.update.assert_called_once()

    @patch("app.services.firestore_service.get_firestore")
    def test_update_invoice_data_not_found(self, mock_firestore):
        """Test update fails when invoice doesn't exist"""
        mock_db = MagicMock()
        mock_firestore.return_value = mock_db

        mock_doc_ref = MagicMock()
        mock_doc = MagicMock()

        mock_doc.exists = False
        mock_doc_ref.get.return_value = mock_doc
        mock_db.collection.return_value.document.return_value = mock_doc_ref

        service = FirestoreService()

        result = service.update_invoice_data(
            "inv-nonexistent", "user-123", {"vendor": "test"}
        )

        assert result is None

    @patch("app.services.firestore_service.get_firestore")
    def test_update_invoice_data_ownership_check_fails(self, mock_firestore):
        """Test update fails when user doesn't own invoice"""
        mock_db = MagicMock()
        mock_firestore.return_value = mock_db

        mock_doc_ref = MagicMock()
        mock_doc = MagicMock()

        mock_doc.exists = True
        mock_doc.to_dict.return_value = {
            "user_id": "user-999",  # Different user
            "vendor": "VENDOR",
        }

        mock_doc_ref.get.return_value = mock_doc
        mock_db.collection.return_value.document.return_value = mock_doc_ref

        service = FirestoreService()

        result = service.update_invoice_data("inv-123", "user-123", {"vendor": "test"})

        assert result is None
        # Verify update was NOT called
        mock_doc_ref.update.assert_not_called()

    @patch("app.services.firestore_service.get_firestore")
    def test_update_invoice_data_preserves_audit_trail(self, mock_firestore):
        """Test that update includes audit trail (who, when)"""
        mock_db = MagicMock()
        mock_firestore.return_value = mock_db

        mock_doc_ref = MagicMock()
        mock_doc = MagicMock()
        mock_updated_doc = MagicMock()

        mock_doc.exists = True
        mock_doc.to_dict.return_value = {"user_id": "user-123"}
        mock_updated_doc.to_dict.return_value = {
            "user_id": "user-123",
            "corrected_ocr_data": {"vendor": "NEW"},
            "data_corrected_by": "user-123",
            "data_corrected_at": "2024-01-15T10:00:00+00:00",
        }

        mock_doc_ref.get.side_effect = [mock_doc, mock_updated_doc]
        mock_db.collection.return_value.document.return_value = mock_doc_ref

        service = FirestoreService()
        result = service.update_invoice_data("inv-123", "user-123", {"vendor": "NEW"})

        # Verify audit fields are present
        assert result["data_corrected_by"] == "user-123"
        assert result["data_corrected_at"] is not None

        # Verify update payload included corrected_ocr_data
        call_args = mock_doc_ref.update.call_args[0][0]
        assert "corrected_ocr_data" in call_args
        assert "data_corrected_by" in call_args
        assert "data_corrected_at" in call_args

    @patch("app.services.firestore_service.get_firestore")
    def test_update_invoice_data_partial_update(self, mock_firestore):
        """Test updating only some fields (partial update)"""
        mock_db = MagicMock()
        mock_firestore.return_value = mock_db

        mock_doc_ref = MagicMock()
        mock_doc = MagicMock()
        mock_updated_doc = MagicMock()

        mock_doc.exists = True
        mock_doc.to_dict.return_value = {"user_id": "user-123"}
        mock_updated_doc.to_dict.return_value = {
            "user_id": "user-123",
            "corrected_ocr_data": {"vendor": "ONLY_THIS"},
        }

        mock_doc_ref.get.side_effect = [mock_doc, mock_updated_doc]
        mock_db.collection.return_value.document.return_value = mock_doc_ref

        service = FirestoreService()

        # Only update vendor, not other fields
        corrected_data = {"vendor": "ONLY_THIS"}
        result = service.update_invoice_data("inv-123", "user-123", corrected_data)

        # Verify only provided fields were sent in update
        call_args = mock_doc_ref.update.call_args[0][0]
        assert call_args["corrected_ocr_data"] == {"vendor": "ONLY_THIS"}


class TestUpdateInvoiceCorrectedDataEndpoint:
    """Test SCRUM-117: PATCH /api/v1/invoices/{invoice_id}/data endpoint"""

    def setup_method(self):
        """Setup before each test - clear dependency overrides"""
        app.dependency_overrides = {}

    def teardown_method(self):
        """Cleanup after each test - clear dependency overrides"""
        app.dependency_overrides = {}

    def test_patch_update_invoice_data_success(self):
        """Test successful PATCH request to update invoice data"""
        # Create mock user
        mock_user = MagicMock(spec=User)
        mock_user.id = UUID("12345678-1234-5678-1234-567812345678")

        # Override get_current_user dependency
        app.dependency_overrides[get_current_user] = lambda: mock_user

        # Mock Firestore service
        mock_firestore_service = MagicMock()
        mock_firestore_service.update_invoice_data.return_value = {
            "invoice_id": "inv-123",
            "corrected_ocr_data": {
                "vendor": "CORRECTED VENDOR",
                "invoice_date": "2024-01-15",
                "total_amount": 1234.56,
            },
            "status": "corrected",
            "data_corrected_by": "user-123",
            "data_corrected_at": "2024-01-15T10:00:00+00:00",
            "processed_at": None,
        }

        from app.routers.invoices import get_firestore_service

        app.dependency_overrides[get_firestore_service] = lambda: mock_firestore_service

        request_data = {
            "vendor": "CORRECTED VENDOR",
            "invoice_date": "2024-01-15",
            "total_amount": 1234.56,
        }

        response = client.patch(
            "/api/v1/invoices/inv-123/data",
            json=request_data,
        )

        # Verify response
        assert response.status_code == 200
        data = response.json()
        assert data["invoice_id"] == "inv-123"
        assert data["status"] == "corrected"
        app.dependency_overrides.clear()

    def test_patch_update_invoice_data_partial_update(self):
        """Test PATCH with only some fields (partial update)"""
        mock_user = MagicMock(spec=User)
        mock_user.id = UUID("12345678-1234-5678-1234-567812345678")
        app.dependency_overrides[get_current_user] = lambda: mock_user

        mock_firestore_service = MagicMock()
        mock_firestore_service.update_invoice_data.return_value = {
            "invoice_id": "inv-123",
            "corrected_ocr_data": {"vendor": "ONLY_VENDOR"},
            "status": "corrected",
            "data_corrected_at": "2024-01-15T10:30:00",
            "processed_at": "2024-01-15T09:00:00",
        }

        from app.routers.invoices import get_firestore_service

        app.dependency_overrides[get_firestore_service] = lambda: mock_firestore_service

        request_data = {"vendor": "ONLY_VENDOR"}

        response = client.patch(
            "/api/v1/invoices/inv-123/data",
            json=request_data,
        )

        assert response.status_code == 200
        app.dependency_overrides.clear()

    def test_patch_update_invoice_data_not_found(self):
        """Test PATCH returns 404 when invoice not found"""
        mock_user = MagicMock(spec=User)
        mock_user.id = UUID("12345678-1234-5678-1234-567812345678")
        app.dependency_overrides[get_current_user] = lambda: mock_user

        mock_firestore_service = MagicMock()
        mock_firestore_service.update_invoice_data.return_value = None  # Not found

        from app.routers.invoices import get_firestore_service

        app.dependency_overrides[get_firestore_service] = lambda: mock_firestore_service

        request_data = {"vendor": "TEST"}

        response = client.patch(
            "/api/v1/invoices/inv-nonexistent/data",
            json=request_data,
        )

        assert response.status_code == 404
        app.dependency_overrides.clear()

    def test_patch_update_invoice_data_invalid_date_format(self):
        """Test PATCH returns 422 for invalid date format"""
        mock_user = MagicMock(spec=User)
        mock_user.id = UUID("12345678-1234-5678-1234-567812345678")
        app.dependency_overrides[get_current_user] = lambda: mock_user

        # Also mock firestore service (needed for dependency resolution)
        mock_firestore_service = MagicMock()
        from app.routers.invoices import get_firestore_service
        app.dependency_overrides[get_firestore_service] = lambda: mock_firestore_service

        request_data = {"invoice_date": "01/15/2024"}  # Wrong format

        response = client.patch(
            "/api/v1/invoices/inv-123/data",
            json=request_data,
        )

        assert response.status_code == 422
        app.dependency_overrides.clear()

    def test_patch_update_invoice_data_invalid_currency(self):
        """Test PATCH returns 422 for invalid currency code"""
        mock_user = MagicMock(spec=User)
        mock_user.id = UUID("12345678-1234-5678-1234-567812345678")
        app.dependency_overrides[get_current_user] = lambda: mock_user

        # Also mock firestore service (needed for dependency resolution)
        mock_firestore_service = MagicMock()
        from app.routers.invoices import get_firestore_service
        app.dependency_overrides[get_firestore_service] = lambda: mock_firestore_service

        request_data = {"currency": "US"}  # Too short

        response = client.patch(
            "/api/v1/invoices/inv-123/data",
            json=request_data,
        )

        assert response.status_code == 422
        app.dependency_overrides.clear()

    def test_patch_update_invoice_data_negative_amount(self):
        """Test PATCH returns 422 for negative amount"""
        mock_user = MagicMock(spec=User)
        mock_user.id = UUID("12345678-1234-5678-1234-567812345678")
        app.dependency_overrides[get_current_user] = lambda: mock_user

        # Also mock firestore service (needed for dependency resolution)
        mock_firestore_service = MagicMock()
        from app.routers.invoices import get_firestore_service
        app.dependency_overrides[get_firestore_service] = lambda: mock_firestore_service

        request_data = {"total_amount": -100}

        response = client.patch(
            "/api/v1/invoices/inv-123/data",
            json=request_data,
        )

        assert response.status_code == 422
        app.dependency_overrides.clear()

    def test_patch_update_invoice_data_empty_fields(self):
        """Test PATCH returns 400 when no fields provided"""
        mock_user = MagicMock(spec=User)
        mock_user.id = UUID("12345678-1234-5678-1234-567812345678")
        app.dependency_overrides[get_current_user] = lambda: mock_user

        # Also mock firestore service (needed for dependency resolution)
        mock_firestore_service = MagicMock()
        from app.routers.invoices import get_firestore_service
        app.dependency_overrides[get_firestore_service] = lambda: mock_firestore_service

        request_data = {}  # Empty request

        response = client.patch(
            "/api/v1/invoices/inv-123/data",
            json=request_data,
        )

        assert response.status_code == 400
        app.dependency_overrides.clear()

    def test_patch_update_invoice_with_line_items(self):
        """Test PATCH updates line items successfully"""
        mock_user = MagicMock(spec=User)
        mock_user.id = UUID("12345678-1234-5678-1234-567812345678")
        app.dependency_overrides[get_current_user] = lambda: mock_user

        mock_firestore_service = MagicMock()
        mock_firestore_service.update_invoice_data.return_value = {
            "invoice_id": "inv-123",
            "corrected_ocr_data": {
                "line_items": [
                    {
                        "description": "Corrected Item",
                        "quantity": 50,
                        "unit_price": 10.50,
                    }
                ]
            },
            "status": "corrected",
            "data_corrected_at": "2024-01-15T10:30:00",
            "processed_at": "2024-01-15T09:00:00",
        }

        from app.routers.invoices import get_firestore_service

        app.dependency_overrides[get_firestore_service] = lambda: mock_firestore_service

        request_data = {
            "line_items": [
                {
                    "description": "Corrected Item",
                    "quantity": 50,
                    "unit_price": 10.50,
                }
            ]
        }

        response = client.patch(
            "/api/v1/invoices/inv-123/data",
            json=request_data,
        )

        assert response.status_code == 200
        app.dependency_overrides.clear()

    def test_patch_requires_authentication(self):
        """Test PATCH requires valid auth token"""
        from fastapi import HTTPException

        # Don't override - let it fail auth
        request_data = {"vendor": "TEST"}

        response = client.patch(
            "/api/v1/invoices/inv-123/data",
            json=request_data,
        )

        # Should fail auth (no token provided)
        assert response.status_code == 401
