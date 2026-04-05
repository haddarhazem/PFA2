"""
Test invoice schemas (Pydantic validation)
Tests for SCRUM-115: Define Pydantic Schema
"""

import pytest
from pydantic import ValidationError

from app.schemas.invoice import (
    LineItemUpdate,
    InvoiceDataUpdate,
    InvoiceDataResponse,
)


class TestLineItemUpdate:
    """Test LineItemUpdate schema for validating individual line items"""

    def test_valid_line_item(self):
        """Test valid line item passes validation"""
        data = {
            "description": "Printer Paper",
            "quantity": 50.0,
            "unit_price": 10.50,
            "total": 525.00,
        }
        item = LineItemUpdate(**data)
        assert item.description == "Printer Paper"
        assert item.quantity == 50.0
        assert item.unit_price == 10.50
        assert item.total == 525.00

    def test_partial_line_item(self):
        """Test partial line item (only some fields)"""
        data = {"description": "Updated Description"}
        item = LineItemUpdate(**data)
        assert item.description == "Updated Description"
        assert item.quantity is None
        assert item.unit_price is None
        assert item.total is None

    def test_empty_line_item(self):
        """Test empty line item (all optional) is valid"""
        item = LineItemUpdate()
        assert item.description is None
        assert item.quantity is None

    def test_empty_description_fails(self):
        """Test empty description string fails"""
        data = {"description": "   "}  # Only whitespace
        with pytest.raises(ValidationError) as exc_info:
            LineItemUpdate(**data)
        assert "Description cannot be empty" in str(exc_info.value)

    def test_negative_quantity_fails(self):
        """Test negative quantity fails"""
        data = {"quantity": -10}
        with pytest.raises(ValidationError) as exc_info:
            LineItemUpdate(**data)
        assert "greater than 0" in str(exc_info.value).lower()

    def test_zero_quantity_fails(self):
        """Test zero quantity fails"""
        data = {"quantity": 0}
        with pytest.raises(ValidationError) as exc_info:
            LineItemUpdate(**data)
        assert "greater than 0" in str(exc_info.value).lower()

    def test_negative_unit_price_fails(self):
        """Test negative unit price fails"""
        data = {"unit_price": -5.00}
        with pytest.raises(ValidationError) as exc_info:
            LineItemUpdate(**data)
        assert "greater than or equal to 0" in str(exc_info.value).lower()

    def test_negative_total_fails(self):
        """Test negative total fails"""
        data = {"total": -100}
        with pytest.raises(ValidationError) as exc_info:
            LineItemUpdate(**data)
        assert "greater than or equal to 0" in str(exc_info.value).lower()

    def test_zero_unit_price_passes(self):
        """Test zero unit price is allowed (free item)"""
        data = {"unit_price": 0.0}
        item = LineItemUpdate(**data)
        assert item.unit_price == 0.0

    def test_non_numeric_quantity_fails(self):
        """Test non-numeric quantity fails"""
        data = {"quantity": "fifty"}
        with pytest.raises(ValidationError):
            LineItemUpdate(**data)

    def test_whitespace_trimmed_from_description(self):
        """Test whitespace is trimmed from description"""
        data = {"description": "  Paper  "}
        item = LineItemUpdate(**data)
        assert item.description == "Paper"


class TestInvoiceDataUpdate:
    """Test InvoiceDataUpdate schema for validating full invoice corrections"""

    def test_valid_complete_update(self):
        """Test valid complete invoice update"""
        data = {
            "vendor": "ACME Corporation",
            "invoice_date": "2024-01-15",
            "due_date": "2024-02-15",
            "total_amount": 1234.56,
            "currency": "USD",
            "line_items": [
                {"description": "Item 1", "quantity": 10, "unit_price": 50},
                {"description": "Item 2", "quantity": 20, "unit_price": 25},
            ],
        }
        invoice = InvoiceDataUpdate(**data)
        assert invoice.vendor == "ACME Corporation"
        assert invoice.invoice_date == "2024-01-15"
        assert invoice.due_date == "2024-02-15"
        assert invoice.total_amount == 1234.56
        assert invoice.currency == "USD"
        assert len(invoice.line_items) == 2

    def test_partial_update_vendor_only(self):
        """Test partial update with only vendor"""
        data = {"vendor": "New Vendor"}
        invoice = InvoiceDataUpdate(**data)
        assert invoice.vendor == "New Vendor"
        assert invoice.invoice_date is None
        assert invoice.total_amount is None

    def test_empty_update(self):
        """Test empty update (all fields optional)"""
        invoice = InvoiceDataUpdate()
        assert invoice.vendor is None
        assert invoice.invoice_date is None

    def test_empty_vendor_fails(self):
        """Test empty vendor string fails"""
        data = {"vendor": "   "}  # Only whitespace
        with pytest.raises(ValidationError) as exc_info:
            InvoiceDataUpdate(**data)
        assert "Vendor name cannot be empty" in str(exc_info.value)

    def test_vendor_too_long_fails(self):
        """Test vendor name exceeding max length fails"""
        data = {"vendor": "A" * 201}  # 201 chars, max is 200
        with pytest.raises(ValidationError):
            InvoiceDataUpdate(**data)

    def test_invalid_invoice_date_format_fails(self):
        """Test invalid date format fails"""
        data = {"invoice_date": "01/15/2024"}  # Wrong format
        with pytest.raises(ValidationError) as exc_info:
            InvoiceDataUpdate(**data)
        assert "must be in YYYY-MM-DD format" in str(exc_info.value)

    def test_invalid_date_fails(self):
        """Test invalid date (like Feb 30) fails"""
        data = {"invoice_date": "2024-02-30"}  # Feb doesn't have 30 days
        with pytest.raises(ValidationError) as exc_info:
            InvoiceDataUpdate(**data)
        assert "is not a valid date" in str(exc_info.value)

    def test_valid_date_format_passes(self):
        """Test valid date format passes"""
        data = {"invoice_date": "2024-12-31"}
        invoice = InvoiceDataUpdate(**data)
        assert invoice.invoice_date == "2024-12-31"

    def test_negative_total_amount_fails(self):
        """Test negative total amount fails"""
        data = {"total_amount": -1000}
        with pytest.raises(ValidationError) as exc_info:
            InvoiceDataUpdate(**data)
        assert "greater than or equal to 0" in str(exc_info.value).lower()

    def test_zero_total_amount_passes(self):
        """Test zero total amount is allowed"""
        data = {"total_amount": 0.0}
        invoice = InvoiceDataUpdate(**data)
        assert invoice.total_amount == 0.0

    def test_invalid_currency_code_fails(self):
        """Test invalid currency code fails"""
        data = {"currency": "US"}  # Too short, should be 3 letters
        with pytest.raises(ValidationError) as exc_info:
            InvoiceDataUpdate(**data)
        error_str = str(exc_info.value).lower()
        assert "string should have at least 3 characters" in error_str or "length" in error_str

    def test_lowercase_currency_converted_to_uppercase(self):
        """Test lowercase currency code is converted to uppercase"""
        data = {"currency": "usd"}
        invoice = InvoiceDataUpdate(**data)
        assert invoice.currency == "USD"

    def test_valid_line_items_passes(self):
        """Test valid line items passes"""
        data = {
            "line_items": [
                {"description": "Item 1", "quantity": 10, "unit_price": 50}
            ]
        }
        invoice = InvoiceDataUpdate(**data)
        assert len(invoice.line_items) == 1

    def test_empty_line_items_list_fails(self):
        """Test empty line items list fails"""
        data = {"line_items": []}
        with pytest.raises(ValidationError) as exc_info:
            InvoiceDataUpdate(**data)
        assert "cannot be empty" in str(exc_info.value)

    def test_vendor_whitespace_trimmed(self):
        """Test vendor whitespace is trimmed"""
        data = {"vendor": "  ACME Corp  "}
        invoice = InvoiceDataUpdate(**data)
        assert invoice.vendor == "ACME Corp"

    def test_date_whitespace_trimmed(self):
        """Test date whitespace is trimmed"""
        data = {"invoice_date": "  2024-01-15  "}
        invoice = InvoiceDataUpdate(**data)
        assert invoice.invoice_date == "2024-01-15"

    def test_invalid_line_items_type_fails(self):
        """Test non-list line_items fails"""
        data = {"line_items": "not a list"}
        with pytest.raises(ValidationError) as exc_info:
            InvoiceDataUpdate(**data)
        error_str = str(exc_info.value).lower()
        assert "list" in error_str


class TestInvoiceDataResponse:
    """Test InvoiceDataResponse schema for API responses"""

    def test_valid_response(self):
        """Test valid response data"""
        data = {
            "invoice_id": "invoice-123",
            "vendor": "ACME Corp",
            "invoice_date": "2024-01-15",
            "due_date": "2024-02-15",
            "total_amount": 1234.56,
            "currency": "USD",
            "line_items": [{"description": "Item 1", "quantity": 10}],
            "status": "completed",
            "processed_at": "2024-01-15T10:30:00Z",
            "updated_at": "2024-01-15T10:35:00Z",
        }
        response = InvoiceDataResponse(**data)
        assert response.invoice_id == "invoice-123"
        assert response.vendor == "ACME Corp"

    def test_response_with_optional_fields_none(self):
        """Test response with optional fields as None"""
        data = {
            "invoice_id": "invoice-123",
            "vendor": None,
            "invoice_date": None,
            "due_date": None,
            "total_amount": None,
            "currency": None,
            "line_items": None,
            "status": "pending",
            "processed_at": None,
            "updated_at": "2024-01-15T10:35:00Z",
        }
        response = InvoiceDataResponse(**data)
        assert response.invoice_id == "invoice-123"
        assert response.vendor is None