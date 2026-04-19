from typing import Optional, List
from pydantic import BaseModel, Field

class LLMLineItem(BaseModel):
    """Extremely token-efficient schema for invoice line items."""
    description: Optional[str] = Field(None, description="Item desc")
    quantity: Optional[float] = Field(None, description="Qty")
    unit_price: Optional[float] = Field(None, description="Unit price")
    total_price: Optional[float] = Field(None, description="Total price")

class LLMInvoiceExtraction(BaseModel):
    """
    Strict, token-efficient Pydantic schema for LangChain/Groq extraction.
    All fields are Optional to prevent hallucinations when data is missing.
    Descriptions are kept as short as possible to save input tokens.
    """
    vendor_name: Optional[str] = Field(None, description="Vendor")
    buyer_name: Optional[str] = Field(None, description="Buyer")
    matricule_fiscal: Optional[str] = Field(None, description="Matricule Fiscal")
    invoice_date: Optional[str] = Field(None, description="YYYY-MM-DD")
    due_date: Optional[str] = Field(None, description="YYYY-MM-DD")
    total_amount: Optional[float] = Field(None, description="Total TTC")
    tva_amount: Optional[float] = Field(None, description="TVA")
    currency: Optional[str] = Field(None, description="3-letter ISO, e.g. TND")
    line_items: Optional[List[LLMLineItem]] = Field(None, description="Items")