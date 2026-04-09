"""
Firestore Service
Handles CRUD operations for invoice metadata in Firestore
"""

from typing import Dict, Optional, Any
from datetime import datetime, timezone
from google.cloud.firestore_v1 import FieldFilter
from app.firebase_config import get_firestore
from app.utils.logger import logger


class FirestoreService:
    """
    Service for Firestore operations on invoices collection
    Implements CRUD per endpoint specifications (EP7, EP8, EP9, EP10)
    """

    COLLECTION_NAME = "invoices"

    def __init__(self):
        """Initialize Firestore service with client instance"""
        self.db = get_firestore()

    def create_invoice(
        self,
        user_id: str,
        invoice_id: str,
        file_url: str,
        storage_path: str,
        original_filename: str,
        file_size_bytes: int,
        mime_type: str,
    ) -> Dict[str, Any]:
        """
        Create invoice metadata document in Firestore

        Per EP7 Firestore Document Structure

        Args:
            user_id: UUID of the user (from token)
            invoice_id: UUID of the invoice (auto-generated)
            file_url: Download URL from Firebase Storage
            storage_path: Full path in Storage (invoices/user_id/invoice_id/filename)
            original_filename: Original name of uploaded file
            file_size_bytes: Size of file in bytes
            mime_type: MIME type (image/jpeg, image/png, application/pdf)

        Returns:
            Dict: Created invoice document

        Raises:
            Exception: If Firestore operation fails (500 error)
        """
        try:
            # Build document per EP7 specification
            invoice_data = {
                "user_id": user_id,
                "file_url": file_url,
                "storage_path": storage_path,
                "original_filename": original_filename,
                "file_size_bytes": file_size_bytes,
                "mime_type": mime_type,
                "status": "pending",  # Initial status per spec
                "classification": None,  # Set by OCR later
                "ocr_result": None,  # Set by OCR later
                "uploaded_at": datetime.now(timezone.utc).isoformat(),
                "processed_at": None,  # Set when OCR completes
            }

            logger.info(f"📝 Creating invoice document: {invoice_id}")

            # Create document with custom ID
            doc_ref = self.db.collection(self.COLLECTION_NAME).document(invoice_id)
            doc_ref.set(invoice_data)

            logger.info("✅ Invoice created successfully")

            return {"invoice_id": invoice_id, **invoice_data}

        except Exception as e:
            logger.error(f"❌ Firestore create failed: {str(e)}")
            raise Exception("Upload failed. Please try again.")

    def get_invoice(self, invoice_id: str, user_id: str) -> Optional[Dict[str, Any]]:
        """
        Get single invoice by ID

        Per EP9: Returns invoice if exists and belongs to user

        Args:
            invoice_id: Document ID
            user_id: UUID of requesting user (from token)

        Returns:
            Dict or None: Invoice data if found and owned by user, None otherwise

        Raises:
            Exception: If Firestore connection fails (503 error)
        """
        try:
            logger.info(f"🔍 Fetching invoice: {invoice_id}")

            doc_ref = self.db.collection(self.COLLECTION_NAME).document(invoice_id)
            doc = doc_ref.get()

            if not doc.exists:
                logger.warning(f"⚠️  Invoice not found: {invoice_id}")
                return None

            invoice_data = doc.to_dict()

            # Security check: Verify ownership per EP9
            if invoice_data.get("user_id") != user_id:
                logger.warning(f"🚫 Ownership check failed for {invoice_id}")
                return None  # Return 404, not 403 (per security spec)

            logger.info("✅ Invoice retrieved successfully")

            return {"invoice_id": invoice_id, **invoice_data}

        except Exception as e:
            logger.error(f"❌ Firestore get failed: {str(e)}")
            raise Exception("Service temporarily unavailable")

    def list_invoices(
        self, user_id: str, page: int = 1, limit: int = 20, status: Optional[str] = None
    ) -> Dict[str, Any]:
        """
        List invoices with pagination and filtering

        Per EP8: List user's invoices with pagination

        Args:
            user_id: UUID of user (from token)
            page: Page number (starts from 1)
            limit: Items per page (max 100)
            status: Optional filter (pending, processing, completed, failed)

        Returns:
            Dict with: invoices (list), total (int), page (int), limit (int), pages (int)

        Raises:
            Exception: If Firestore connection fails (503 error)
        """
        try:
            # Validate pagination parameters
            if page < 1:
                raise ValueError("Page must be >= 1")
            if limit < 1 or limit > 100:
                raise ValueError("Limit must be between 1 and 100")

            logger.info(
                f"📋 Listing invoices for user {user_id} (page={page}, limit={limit}, status={status})"
            )

            # Build query - ALWAYS filter by user_id (security per EP8)
            query = self.db.collection(self.COLLECTION_NAME).where(
                filter=FieldFilter("user_id", "==", user_id)
            )

            # Add status filter if provided
            if status:
                query = query.where(filter=FieldFilter("status", "==", status))

            # Order by uploaded_at DESC (most recent first)
            query = query.order_by("uploaded_at", direction="DESCENDING")

            # Get total count (for pagination metadata)
            all_docs = query.stream()
            all_results = [doc for doc in all_docs]
            total = len(all_results)

            # Calculate pagination
            offset = (page - 1) * limit
            total_pages = (total + limit - 1) // limit if total > 0 else 0

            # Get paginated results
            paginated_docs = all_results[offset : offset + limit]

            # Convert to response format per EP8
            invoices = []
            for doc in paginated_docs:
                data = doc.to_dict()
                invoices.append(
                    {
                        "invoice_id": doc.id,
                        "original_filename": data.get("original_filename"),
                        "file_size_bytes": data.get("file_size_bytes"),
                        "mime_type": data.get("mime_type"),
                        "status": data.get("status"),
                        "classification": data.get("classification"),
                        "uploaded_at": data.get("uploaded_at"),
                        "processed_at": data.get("processed_at"),
                        "ocr_result": data.get("ocr_result"),
                    }
                )

            logger.info(f"✅ Found {len(invoices)} invoices (total: {total})")

            return {
                "invoices": invoices,
                "total": total,
                "page": page,
                "limit": limit,
                "pages": total_pages,
            }

        except ValueError:
            # Re-raise validation errors (422 upstream)
            raise
        except Exception as e:
            logger.error(f"❌ Firestore list failed: {str(e)}")
            raise Exception("Service temporarily unavailable")

    def update_invoice(
        self, invoice_id: str, user_id: str, updates: Dict[str, Any]
    ) -> Optional[Dict[str, Any]]:
        """
        Update invoice document

        Used for OCR results, status updates, etc.

        Args:
            invoice_id: Document ID
            user_id: UUID of user (for ownership verification)
            updates: Fields to update

        Returns:
            Dict or None: Updated invoice data if successful

        Raises:
            Exception: If Firestore operation fails
        """
        try:
            logger.info(f"✏️  Updating invoice: {invoice_id}")

            # Get existing document
            doc_ref = self.db.collection(self.COLLECTION_NAME).document(invoice_id)
            doc = doc_ref.get()

            if not doc.exists:
                logger.warning(f"⚠️  Invoice not found: {invoice_id}")
                return None

            invoice_data = doc.to_dict()

            # Verify ownership
            if invoice_data.get("user_id") != user_id:
                logger.warning(f"🚫 Ownership check failed for {invoice_id}")
                return None

            # Update document
            doc_ref.update(updates)

            # Get updated document
            updated_doc = doc_ref.get()
            updated_data = updated_doc.to_dict()

            logger.info("✅ Invoice updated successfully")

            return {"invoice_id": invoice_id, **updated_data}

        except Exception as e:
            logger.error(f"❌ Firestore update failed: {str(e)}")
            raise Exception("Service temporarily unavailable")

    def delete_invoice(self, invoice_id: str, user_id: str) -> bool:
        """
        Delete invoice metadata from Firestore

        Per EP10: Delete invoice document

        Args:
            invoice_id: Document ID
            user_id: UUID of user (for ownership verification)

        Returns:
            bool: True if deleted, False if not found or not owned

        Raises:
            Exception: If Firestore operation fails (500 error)
        """
        try:
            logger.info(f"🗑️  Deleting invoice: {invoice_id}")

            # Get document first (for ownership check)
            doc_ref = self.db.collection(self.COLLECTION_NAME).document(invoice_id)
            doc = doc_ref.get()

            if not doc.exists:
                logger.warning(f"⚠️  Invoice not found: {invoice_id}")
                return False

            invoice_data = doc.to_dict()

            # Verify ownership per EP10
            if invoice_data.get("user_id") != user_id:
                logger.warning(f"🚫 Ownership check failed for {invoice_id}")
                return False

            # Delete document
            doc_ref.delete()

            logger.info("✅ Invoice metadata deleted successfully")

            return True

        except Exception as e:
            logger.error(f"❌ Firestore delete failed: {str(e)}")
            # Per EP10: Log orphaned record
            logger.error(f"🚨 ORPHANED FIRESTORE RECORD: {invoice_id}")
            raise Exception("Delete failed. Please try again.")

    def update_invoice_data(
        self, invoice_id: str, user_id: str, corrected_data: Dict[str, Any]
    ) -> Optional[Dict[str, Any]]:
        """
        Update user-corrected OCR data for an invoice

        Handles user corrections to extracted invoice data (vendor, dates, amounts, line items).
        Per SCRUM-116: Firestore Service Update for user-corrected OCR data

        Args:
            invoice_id: Document ID of the invoice
            user_id: UUID of user (for ownership verification and audit trail)
            corrected_data: Dict with corrected fields from InvoiceDataUpdate schema
                           (vendor, invoice_date, due_date, total_amount, currency, line_items)

        Returns:
            Dict or None: Updated invoice data if successful, None if not found/not owned

        Raises:
            Exception: If Firestore operation fails
        """
        try:
            logger.info(f"✏️  Updating user-corrected data for invoice: {invoice_id}")

            # Get existing document
            doc_ref = self.db.collection(self.COLLECTION_NAME).document(invoice_id)
            doc = doc_ref.get()

            if not doc.exists:
                logger.warning(f"⚠️  Invoice not found: {invoice_id}")
                return None

            invoice_data = doc.to_dict()

            # Verify ownership (security check)
            if invoice_data.get("user_id") != user_id:
                logger.warning(f"🚫 Ownership check failed for {invoice_id}")
                return None

            # Prepare update payload with audit trail
            update_payload = {
                "corrected_ocr_data": corrected_data,  # Store corrected data
                "data_corrected_by": user_id,  # User who made corrections
                "data_corrected_at": datetime.now(timezone.utc).isoformat(),  # Timestamp
                "status": "corrected",  # Mark as user-corrected
            }

            # Update document in Firestore
            doc_ref.update(update_payload)

            # Get updated document
            updated_doc = doc_ref.get()
            updated_data = updated_doc.to_dict()

            logger.info(
                f"✅ Invoice data corrected successfully: {invoice_id} | Fields updated: {list(corrected_data.keys())}"
            )

            return {"invoice_id": invoice_id, **updated_data}

        except Exception as e:
            logger.error(f"❌ Failed to update invoice data: {str(e)}")
            raise Exception("Service temporarily unavailable")

    def get_storage_path(self, invoice_id: str) -> Optional[str]:
        """
        Get storage_path from invoice document

        Used in EP10 delete flow to delete file from Storage

        Args:
            invoice_id: Document ID

        Returns:
            str or None: storage_path if found, None otherwise
        """
        try:
            doc_ref = self.db.collection(self.COLLECTION_NAME).document(invoice_id)
            doc = doc_ref.get()

            if not doc.exists:
                return None

            return doc.to_dict().get("storage_path")

        except Exception as e:
            logger.error(f"❌ Error getting storage path: {str(e)}")
            return None
