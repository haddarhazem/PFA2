"""
Firebase Storage Service
Handles file uploads and deletions to Firebase Storage
"""

import os
import tempfile
from typing import BinaryIO, Tuple
from datetime import timedelta
import mimetypes
from app.firebase_config import get_storage_bucket
from app.utils.logger import logger


class FirebaseStorageService:
    """
    Service for Firebase Storage operations
    Implements upload and delete functionality per endpoint specification
    """

    # Validation constants from EP7 specification
    MAX_FILE_SIZE = 10 * 1024 * 1024  # 10MB in bytes
    ALLOWED_MIME_TYPES = {"image/jpeg", "image/png", "application/pdf"}
    ALLOWED_EXTENSIONS = {".jpg", ".jpeg", ".png", ".pdf"}

    def __init__(self):
        """Initialize storage service with bucket instance"""
        self.bucket = get_storage_bucket()

    def upload_invoice(
        self, user_id: str, invoice_id: str, file: BinaryIO, original_filename: str
    ) -> Tuple[str, str]:
        """
        Upload invoice file to Firebase Storage

        Path structure per EP7: invoices/{user_id}/{invoice_id}/{original_filename}

        Args:
            user_id: UUID of the user
            invoice_id: UUID of the invoice
            file: File-like object (from FastAPI UploadFile)
            original_filename: Original name of the uploaded file

        Returns:
            Tuple[str, str]: (download_url, storage_path)

        Raises:
            ValueError: If file validation fails
            Exception: If upload to Firebase fails (503 error upstream)
        """
        try:
            # Validate file
            self._validate_file(file, original_filename)

            # Build storage path per specification
            storage_path = f"invoices/{user_id}/{invoice_id}/{original_filename}"

            logger.info(f"📤 Uploading file to: {storage_path}")

            # Get blob reference
            blob = self.bucket.blob(storage_path)

            # Detect content type
            content_type = self._get_content_type(original_filename)

            # Upload file
            file.seek(0)  # Reset file pointer to start
            blob.upload_from_file(
                file, content_type=content_type, timeout=60  # 60 second timeout
            )

            # Get download URL with signed URL (works with uniform bucket-level access)
            download_url = blob.generate_signed_url(
                version="v4",
                expiration=timedelta(days=7),  # URL valid for 1 year
                method="GET",
            )

            logger.info(f"✅ Upload successful: {download_url}")

            return download_url, storage_path

        except ValueError as e:
            # Validation error - will map to 413 or 415 in endpoint
            logger.error(f"❌ Validation error: {str(e)}")
            raise

        except Exception as e:
            # Firebase error - will map to 503 in endpoint
            logger.error(f"❌ Storage upload failed: {str(e)}")
            raise Exception(f"File storage is temporarily unavailable: {str(e)}")

    def delete_invoice(self, storage_path: str) -> bool:
        """
        Delete invoice file from Firebase Storage

        Used in rollback logic (EP7) and delete endpoint (EP10)

        Args:
            storage_path: Full path in Storage (e.g., "invoices/user_id/invoice_id/file.jpg")

        Returns:
            bool: True if deleted successfully, False if file doesn't exist

        Raises:
            Exception: If deletion fails (503 error)
        """
        try:
            logger.info(f"🗑️  Deleting file: {storage_path}")

            blob = self.bucket.blob(storage_path)

            # Check if blob exists
            if not blob.exists():
                logger.warning(f"⚠️  File not found: {storage_path}")
                return False

            # Delete blob
            blob.delete()

            logger.info("✅ File deleted successfully")
            return True

        except Exception as e:
            logger.error(f"❌ Storage delete failed: {str(e)}")
            # Per EP10: Log orphaned file but don't block user
            logger.error(f"🚨 ORPHANED FILE: {storage_path}")
            raise Exception(f"File storage is temporarily unavailable: {str(e)}")

    def download_to_temp(self, storage_path: str) -> str:
        """
        Download a file from Firebase Storage to a local temporary file.
        Required for Docling OCR processing (SCRUM-95).

        Args:
            storage_path: Full path in Storage

        Returns:
            str: Path to the local temporary file

        Raises:
            Exception: If download fails or file not found
        """
        try:
            logger.info(f"📥 Initiating download to temp for: {storage_path}")
            
            blob = self.bucket.blob(storage_path)
            if not blob.exists():
                logger.error(f"❌ File not found in storage: {storage_path}")
                raise FileNotFoundError(f"File not found: {storage_path}")

            # Create a named temp file, preserving the file extension for Docling
            _, ext = os.path.splitext(storage_path)
            fd, temp_path = tempfile.mkstemp(suffix=ext)
            os.close(fd)  # Close the file descriptor immediately to avoid locking issues

            blob.download_to_filename(temp_path)
            logger.info(f"✅ Downloaded to temporary path: {temp_path}")
            return temp_path
        except Exception as e:
            logger.error(f"❌ Failed to download file to temp: {str(e)}")
            raise Exception(f"Failed to download file for processing: {str(e)}")

    def file_exists(self, storage_path: str) -> bool:
        """
        Check if file exists in Storage

        Args:
            storage_path: Full path in Storage

        Returns:
            bool: True if file exists, False otherwise
        """
        try:
            blob = self.bucket.blob(storage_path)
            return blob.exists()
        except Exception as e:
            logger.error(f"❌ Error checking file existence: {str(e)}")
            return False

    def _validate_file(self, file: BinaryIO, filename: str) -> None:
        """
        Validate file size and type per EP7 specification

        Args:
            file: File-like object
            filename: Original filename

        Raises:
            ValueError: If validation fails (413 or 415 upstream)
        """
        # Check file size (413 Payload Too Large)
        file.seek(0, 2)  # Seek to end
        file_size = file.tell()
        file.seek(0)  # Reset to start

        if file_size > self.MAX_FILE_SIZE:
            raise ValueError("File too large. Maximum size is 10MB.")

        if file_size == 0:
            raise ValueError("No file provided")

        # Check file extension (415 Unsupported Media Type)
        file_ext = self._get_file_extension(filename)
        if file_ext.lower() not in self.ALLOWED_EXTENSIONS:
            raise ValueError("Unsupported file type. Allowed: JPG, PNG, PDF.")

        logger.info(f"✅ File validation passed: {filename} ({file_size} bytes)")

    def _get_file_extension(self, filename: str) -> str:
        """Extract file extension from filename"""
        import os

        _, ext = os.path.splitext(filename)
        return ext

    def _get_content_type(self, filename: str) -> str:
        """
        Detect MIME type from filename

        Returns:
            str: MIME type (defaults to application/octet-stream)
        """
        content_type, _ = mimetypes.guess_type(filename)

        # Validate MIME type
        if content_type and content_type in self.ALLOWED_MIME_TYPES:
            return content_type

        # Default fallback
        ext = self._get_file_extension(filename).lower()
        mime_map = {
            ".jpg": "image/jpeg",
            ".jpeg": "image/jpeg",
            ".png": "image/png",
            ".pdf": "application/pdf",
        }

        return mime_map.get(ext, "application/octet-stream")
