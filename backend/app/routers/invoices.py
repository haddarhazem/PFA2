"""
Invoice Endpoints
Handles invoice upload, retrieval, and deletion
"""

from typing import Optional
from fastapi import APIRouter, UploadFile, File, HTTPException, status, Depends
from fastapi.responses import JSONResponse
from pydantic import BaseModel
from datetime import datetime, timezone
import uuid

from app.services.firebase_storage_service import FirebaseStorageService
from app.services.firestore_service import FirestoreService
from app.utils.logger import logger

# TODO: Import auth dependency when implemented
# from app.middleware.auth import get_current_user

router = APIRouter(prefix="/invoices", tags=["invoices"])


# ============================================
# DEPENDENCY INJECTION (Lazy Initialization)
# ============================================

def get_storage_service():
    """Dependency: Get Storage service instance"""
    return FirebaseStorageService()

def get_firestore_service():
    """Dependency: Get Firestore service instance"""
    return FirestoreService()


# ============================================
# RESPONSE MODELS
# ============================================

class InvoiceUploadResponse(BaseModel):
    invoice_id: str
    original_filename: str
    file_size_bytes: int
    mime_type: str
    status: str
    uploaded_at: str
    message: str


# ============================================
# ENDPOINTS
# ============================================

@router.post(
    "/upload",
    response_model=InvoiceUploadResponse,
    status_code=status.HTTP_201_CREATED,
    responses={
        201: {"description": "Invoice uploaded successfully"},
        401: {"description": "Invalid or expired token"},
        413: {"description": "File too large. Maximum size is 10MB."},
        415: {"description": "Unsupported file type. Allowed: JPG, PNG, PDF."},
        422: {"description": "No file provided"},
        500: {"description": "Upload failed. Please try again."},
        503: {"description": "File storage is temporarily unavailable. Please try again later."}
    }
)
async def upload_invoice(
    file: UploadFile = File(...),
    storage_service: FirebaseStorageService = Depends(get_storage_service),
    firestore_service: FirestoreService = Depends(get_firestore_service),
    # TODO: Add auth dependency when auth is implemented
    # current_user: dict = Depends(get_current_user)
):
    """
    Upload invoice file and store metadata
    
    Per EP7 Specification:
    - Validates file size (<10MB) and format (JPG/PNG/PDF)
    - Uploads to Firebase Storage
    - Saves metadata to Firestore
    - Implements rollback on Firestore failure
    
    Auth Required: Yes (Bearer token)
    Database: Firebase Storage + Firestore
    Task: SCRUM-45
    """
    
    # TODO: Get user_id from token when auth is implemented
    # For now, use temporary user_id
    user_id = "550e8400-e29b-41d4-a716-446655440000"
    
    invoice_id = None
    storage_path = None
    
    try:
        # ============================================
        # STEP 1: Validate File
        # ============================================
        
        if not file:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="No file provided"
            )
        
        logger.info(f"📤 Starting upload for user {user_id}: {file.filename}")
        
        # Generate unique invoice ID
        invoice_id = str(uuid.uuid4()).replace("-", "")
        
        # ============================================
        # STEP 2: Upload to Firebase Storage
        # ============================================
        
        try:
            file_url, storage_path = storage_service.upload_invoice(
                user_id=user_id,
                invoice_id=invoice_id,
                file=file.file,
                original_filename=file.filename
            )
            
            logger.info(f"✅ Storage upload successful: {file_url}")
            
        except ValueError as e:
            # Validation error (413 or 415)
            error_msg = str(e)
            
            if "too large" in error_msg:
                raise HTTPException(
                    status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
                    detail="File too large. Maximum size is 10MB."
                )
            elif "Unsupported file type" in error_msg:
                raise HTTPException(
                    status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
                    detail="Unsupported file type. Allowed: JPG, PNG, PDF."
                )
            else:
                raise HTTPException(
                    status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                    detail=error_msg
                )
                
        except Exception as e:
            # Firebase Storage unavailable (503)
            logger.error(f"❌ Storage error: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="File storage is temporarily unavailable. Please try again later."
            )
        
        # ============================================
        # STEP 3: Save Metadata to Firestore
        # ============================================
        
        try:
            # Get file size
            file.file.seek(0, 2)  # Seek to end
            file_size = file.file.tell()
            
            # Detect MIME type
            mime_type = storage_service._get_content_type(file.filename)
            
            invoice_data = firestore_service.create_invoice(
                user_id=user_id,
                invoice_id=invoice_id,
                file_url=file_url,
                storage_path=storage_path,
                original_filename=file.filename,
                file_size_bytes=file_size,
                mime_type=mime_type
            )
            
            logger.info(f"✅ Firestore save successful")
            
        except Exception as firestore_error:
            # ============================================
            # ROLLBACK: Delete file from Storage
            # ============================================
            
            logger.error(f"❌ Firestore error: {str(firestore_error)}")
            logger.warning(f"🔄 Initiating rollback for invoice {invoice_id}")
            
            try:
                # Attempt to delete uploaded file
                storage_service.delete_invoice(storage_path)
                logger.info(f"✅ Rollback successful: File deleted from Storage")
                
            except Exception as delete_error:
                # Storage delete failed - log orphaned file
                logger.error(f"❌ Rollback failed: {str(delete_error)}")
                logger.error(f"🚨 ORPHANED FILE: {storage_path}")
            
            # Return 500 after rollback attempt
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Upload failed. Please try again."
            )
        
        # ============================================
        # STEP 4: Return Success Response (201)
        # ============================================
        
        response = InvoiceUploadResponse(
            invoice_id=invoice_id,
            original_filename=file.filename,
            file_size_bytes=file_size,
            mime_type=mime_type,
            status="pending",
            uploaded_at=datetime.now(timezone.utc).isoformat(),
            message="Invoice uploaded successfully"
        )
        
        logger.info(f"🎉 Upload complete: {invoice_id}")
        
        return response
        
    except HTTPException:
        # Re-raise HTTP exceptions (already formatted)
        raise
        
    except Exception as e:
        # Unexpected error
        logger.error(f"❌ Unexpected error: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Upload failed. Please try again."
        )