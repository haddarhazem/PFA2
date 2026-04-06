"""
Invoice Schema
Pydantic models for validating user-corrected OCR invoice data
"""

import re
from datetime import datetime
from typing import Optional, List

from pydantic import BaseModel, Field, field_validator, ConfigDict


# ── Request: Line Item Update ──
class LineItemUpdate(BaseModel):
    """
    Schema for correcting a single line item in an invoice.
    
    Used when user corrects OCR mistakes in individual line items.
    All fields are optional - user can correct one or multiple fields.
    
    Example:
        User corrects: {"description": "Corrected Item Name", "quantity": 50}
    """

    description: Optional[str] = Field(
        None,
        min_length=1,
        max_length=500,
        description="Item description (e.g., 'Printer Paper')",
        examples=["Printer Paper"],
    )

    quantity: Optional[float] = Field(
        None,
        gt=0,
        description="Quantity of item (must be positive)",
        examples=[50.0],
    )

    unit_price: Optional[float] = Field(
        None,
        ge=0,
        description="Unit price per item (must be >= 0)",
        examples=[10.50],
    )

    total: Optional[float] = Field(
        None,
        ge=0,
        description="Total for this line (quantity * unit_price, must be >= 0)",
        examples=[525.00],
    )

    # ── Validators ──
    @field_validator("description")
    @classmethod
    def validate_description(cls, v: Optional[str]) -> Optional[str]:
        """Trim whitespace from description."""
        if v is None:
            return v
        v = v.strip()
        if not v:
            raise ValueError("Description cannot be empty")
        return v

    @field_validator("quantity", "unit_price", "total")
    @classmethod
    def validate_amounts(cls, v: Optional[float], info) -> Optional[float]:
        """Validate numeric amounts."""
        if v is None:
            return v
        
        # Check if it's a valid number
        if not isinstance(v, (int, float)):
            raise ValueError(f"{info.field_name} must be a number")
        
        # Special checks for each field
        if info.field_name == "quantity" and v <= 0:
            raise ValueError("Quantity must be greater than 0")
        
        if info.field_name in ["unit_price", "total"] and v < 0:
            raise ValueError(f"{info.field_name} cannot be negative")
        
        return v


# ── Request: Invoice Data Update ──
class InvoiceDataUpdate(BaseModel):
    """
    Schema for correcting extracted invoice data.
    
    Allows user to correct OCR mistakes in invoice details.
    All fields are optional (partial update allowed).
    User can correct vendor name, dates, amounts, line items, etc.
    
    Example:
        {
            "vendor": "ACME Corporation",
            "invoice_date": "2024-01-15",
            "total_amount": 1234.56,
            "line_items": [
                {"description": "Item 1", "quantity": 10, "unit_price": 50}
            ]
        }
    """

    vendor: Optional[str] = Field(
        None,
        min_length=1,
        max_length=200,
        description="Vendor/supplier name",
        examples=["ACME Corporation"],
    )

    invoice_date: Optional[str] = Field(
        None,
        description="Invoice issue date (YYYY-MM-DD format)",
        examples=["2024-01-15"],
    )

    due_date: Optional[str] = Field(
        None,
        description="Invoice due date (YYYY-MM-DD format)",
        examples=["2024-02-15"],
    )

    total_amount: Optional[float] = Field(
        None,
        ge=0,
        description="Total invoice amount (must be >= 0)",
        examples=[1234.56],
    )

    currency: Optional[str] = Field(
        None,
        min_length=3,
        max_length=3,
        description="ISO 4217 currency code (e.g., USD, EUR, GBP)",
        examples=["USD"],
    )

    buyer: Optional[str] = Field(
        None,
        max_length=200,
        description="Buyer/customer name",
        examples=["Customer Company"],
    )

    matricule_fiscal: Optional[str] = Field(
        None,
        max_length=50,
        description="Matricule Fiscal (Tax ID)",
        examples=["1234567890"],
    )

    tva_amount: Optional[float] = Field(
        None,
        ge=0,
        description="Tax (TVA) amount (must be >= 0)",
        examples=[234.56],
    )

    line_items: Optional[List[LineItemUpdate]] = Field(
        None,
        description="List of corrected line items",
        examples=[[{"description": "Item 1", "quantity": 10, "unit_price": 50}]],
    )

    # ── Validators ──
    @field_validator("vendor")
    @classmethod
    def validate_vendor(cls, v: Optional[str]) -> Optional[str]:
        """Trim and validate vendor name."""
        if v is None:
            return v
        v = v.strip()
        if not v:
            raise ValueError("Vendor name cannot be empty")
        return v

    @field_validator("invoice_date", "due_date")
    @classmethod
    def validate_date_format(cls, v: Optional[str], info) -> Optional[str]:
        r"""
        Validate date is in YYYY-MM-DD format.
        Uses regex: ^\d{4}-\d{2}-\d{2}$
        """
        if v is None:
            return v
        
        v = v.strip()
        
        # Check format with regex
        if not re.match(r"^\d{4}-\d{2}-\d{2}$", v):
            raise ValueError(
                f"{info.field_name} must be in YYYY-MM-DD format (e.g., 2024-01-15)"
            )
        
        # Verify it's a valid date
        try:
            datetime.strptime(v, "%Y-%m-%d")
        except ValueError:
            raise ValueError(f"{info.field_name} is not a valid date")
        
        return v

    @field_validator("total_amount")
    @classmethod
    def validate_total_amount(cls, v: Optional[float]) -> Optional[float]:
        """Validate total amount."""
        if v is None:
            return v
        
        if not isinstance(v, (int, float)):
            raise ValueError("Total amount must be a number")
        
        if v < 0:
            raise ValueError("Total amount cannot be negative")
        
        return v

    @field_validator("currency")
    @classmethod
    def validate_currency(cls, v: Optional[str]) -> Optional[str]:
        """Validate currency code is uppercase and 3 letters."""
        if v is None:
            return v
        
        v = v.strip().upper()
        
        if not re.match(r"^[A-Z]{3}$", v):
            raise ValueError("Currency must be 3-letter ISO 4217 code (e.g., USD, EUR)")
        
        return v

    @field_validator("line_items")
    @classmethod
    def validate_line_items(cls, v: Optional[List[LineItemUpdate]]) -> Optional[List[LineItemUpdate]]:
        """Validate line items list."""
        if v is None:
            return v
        
        if not isinstance(v, list):
            raise ValueError("Line items must be a list")
        
        if len(v) == 0:
            raise ValueError("Line items list cannot be empty if provided")
        
        return v


# ── Response: Invoice Data (returned by API) ──
class InvoiceDataResponse(BaseModel):
    """
    Schema for invoice data in API responses.
    
    Returned when retrieving invoice details or after successful update.
    """

    invoice_id: str
    vendor: Optional[str]
    invoice_date: Optional[str]
    due_date: Optional[str]
    total_amount: Optional[float]
    currency: Optional[str]
    line_items: Optional[List[dict]]
    status: str
    processed_at: Optional[str]
    updated_at: str

    model_config = ConfigDict(from_attributes=True)