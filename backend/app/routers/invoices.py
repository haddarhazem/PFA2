"""
Invoice Endpoints
Handles invoice upload, retrieval, and deletion
"""

from typing import Optional
from fastapi import APIRouter, UploadFile, File, HTTPException, status, Depends
from fastapi.concurrency import run_in_threadpool
from fastapi.responses import JSONResponse
from pydantic import BaseModel
from datetime import datetime, timezone
import uuid

from app.services.firebase_storage_service import FirebaseStorageService
from app.services.firestore_service import FirestoreService
from app.utils.logger import logger

from app.dependencies.auth import get_current_user  
from app.models.user import User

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

class InvoiceDeleteResponse(BaseModel):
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
    current_user: User = Depends(get_current_user)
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
    
    
    user_id = str(current_user.id)
    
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
    
@router.delete(
    "/{invoice_id}",
    status_code=status.HTTP_200_OK,
    response_model=InvoiceDeleteResponse,
    responses={
        200: {"description": "Invoice deleted successfully"},
        401: {"description": "Invalid or expired token"},
        404: {"description": "Invoice not found"},
        500: {"description": "Delete failed. Please try again."},
        503: {"description": "Service temporarily unavailable"}
    }
)
async def delete_invoice(
    invoice_id: str,
    firestore_service: FirestoreService = Depends(get_firestore_service),
    storage_service: FirebaseStorageService = Depends(get_storage_service),
    current_user: User = Depends(get_current_user)
):
    user_id = str(current_user.id)
    logger.info(f"🗑️ Initiating deletion for invoice {invoice_id} by user {user_id}")

    # Step 1: Fetch the invoice document from Firestore.
    try:
        invoice_doc = await run_in_threadpool(firestore_service.get_invoice, invoice_id, user_id)
    except Exception as e:
        logger.error(f"❌ Error fetching invoice for deletion: {e}")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Service temporarily unavailable"
        )

    # Step 2: Verify ownership and existence. If not found, return 404.
    # This prevents ID probing and handles missing documents gracefully.
    if not invoice_doc:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Invoice not found"
        )

    storage_path = invoice_doc.get("storage_path")

    # Step 3: Delete from Firebase Storage (with partial failure logic)
    if storage_path:
        try:
            await run_in_threadpool(storage_service.delete_invoice, storage_path)
        except Exception as e:
            logger.error(f"⚠️ Storage deletion failed for '{storage_path}' but proceeding with Firestore deletion. Error: {e}")
            logger.warning(f"🚨 ORPHANED FILE (will be deleted from DB): {storage_path}")
    else:
        logger.warning(f"⚠️ No storage path found for invoice {invoice_id}. Skipping Storage deletion.")

    # Step 4: Delete metadata from Firestore
    try:
        deleted = await run_in_threadpool(firestore_service.delete_invoice, invoice_id, user_id)
        if not deleted:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Invoice not found"
            )
    except Exception as e:
        # Per spec: If Firestore delete fails, it's a 500. The service method logs the orphaned record.
        logger.error(f"❌ CRITICAL: Firestore delete failed for {invoice_id} after storage operation. Error: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Delete failed. Please try again."
        )
    
    # Step 5: Return success response
    logger.info(f"✅ Invoice {invoice_id} deleted successfully")
    return InvoiceDeleteResponse(message="Invoice deleted successfully")