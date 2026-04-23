"""
Invoice Endpoints
Handles invoice upload, retrieval, and deletion
"""

from typing import Optional, List
from fastapi import APIRouter, UploadFile, File, HTTPException, status, Depends, Query, BackgroundTasks, Response
from fastapi.concurrency import run_in_threadpool
from pydantic import BaseModel
from datetime import datetime, timezone
import uuid

from app.services.firebase_storage_service import FirebaseStorageService
from app.services.firestore_service import FirestoreService
from app.services.ocr_service import process_invoice_task
from app.dependencies.auth import get_current_user
from app.models.user import User
from app.schemas.invoice import InvoiceDataUpdate, InvoiceDataResponse
from app.utils.logger import logger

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
    """Upload response per EP7"""

    invoice_id: str
    original_filename: str
    file_size_bytes: int
    mime_type: str
    status: str
    uploaded_at: str
    message: str


class InvoiceDeleteResponse(BaseModel):
    message: str


class InvoiceListItem(BaseModel):
    """Single invoice in list response per EP8"""

    invoice_id: str
    original_filename: str
    file_size_bytes: int
    mime_type: str
    status: str
    classification: Optional[str] = None
    uploaded_at: str
    processed_at: Optional[str] = None
    ocr_result: Optional[dict] = None


class InvoiceListResponse(BaseModel):
    """Paginated invoice list response per EP8"""

    invoices: List[InvoiceListItem]
    total: int
    page: int
    limit: int
    pages: int


class InvoiceDetailResponse(BaseModel):
    """Single invoice detail response per EP9 - SCRUM-42"""

    invoice_id: str
    original_filename: str
    file_url: str  # ⭐ Include download URL
    file_size_bytes: int
    mime_type: str
    status: str
    classification: Optional[str] = None
    ocr_result: Optional[dict] = None  # ⭐ Include OCR results
    uploaded_at: str
    processed_at: Optional[str] = None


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
        503: {
            "description": "File storage is temporarily unavailable. Please try again later."
        },
    },
)
async def upload_invoice(
    background_tasks: BackgroundTasks,
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
    storage_service: FirebaseStorageService = Depends(get_storage_service),
    firestore_service: FirestoreService = Depends(get_firestore_service),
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

    # Get user_id from authenticated user (EP7 security requirement)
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
                detail="No file provided",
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
                original_filename=file.filename,
            )

            logger.info(f"✅ Storage upload successful: {file_url}")

        except ValueError as e:
            # Validation error (413 or 415)
            error_msg = str(e)
            logger.warning(f"📋 File validation failed: {error_msg}")

            if "too large" in error_msg:
                raise HTTPException(
                    status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
                    detail="File too large. Maximum size is 10MB.",
                )
            elif "Unsupported file type" in error_msg:
                raise HTTPException(
                    status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
                    detail="Unsupported file type. Allowed: JPG, PNG, PDF.",
                )
            else:
                raise HTTPException(
                    status_code=status.HTTP_422_UNPROCESSABLE_ENTITY, detail=error_msg
                )

        except Exception as e:
            # Firebase Storage unavailable (503)
            logger.error(f"❌ Storage error: {str(e)}")
            logger.error(f"Storage error type: {type(e).__name__}")
            logger.error(f"Storage error details: {repr(e)}")
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail=f"File storage failed: {str(e)[:200]}",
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

            firestore_service.create_invoice(
                user_id=user_id,
                invoice_id=invoice_id,
                file_url=file_url,
                storage_path=storage_path,
                original_filename=file.filename,
                file_size_bytes=file_size,
                mime_type=mime_type,
            )

            logger.info("✅ Firestore save successful")

        except Exception as firestore_error:
            # ============================================
            # ROLLBACK: Delete file from Storage
            # ============================================

            logger.error(f"❌ Firestore error: {str(firestore_error)}")
            logger.error(f"Firestore error type: {type(firestore_error).__name__}")
            logger.error(f"Firestore error details: {repr(firestore_error)}")
            logger.warning(f"🔄 Initiating rollback for invoice {invoice_id}")

            try:
                # Attempt to delete uploaded file
                storage_service.delete_invoice(storage_path)
                logger.info("✅ Rollback successful: File deleted from Storage")

            except Exception as delete_error:
                # Storage delete failed - log orphaned file
                logger.error(f"❌ Rollback failed: {str(delete_error)}")
                logger.error(f"🚨 ORPHANED FILE: {storage_path}")

            # Return 500 after rollback attempt with more details for debugging
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail=f"Upload failed: {str(firestore_error)[:200]}",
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
            message="Invoice uploaded successfully",
        )

        logger.info(f"🎉 Upload complete: {invoice_id}")
        
        # ============================================
        # STEP 5: Queue Background OCR Task
        # ============================================
        background_tasks.add_task(
            process_invoice_task,
            invoice_id=invoice_id,
            user_id=user_id,
            storage_path=storage_path,
            firestore_service=firestore_service,
            storage_service=storage_service,
            fcm_token=current_user.fcm_token
        )

        return response

    except HTTPException:
        # Re-raise HTTP exceptions (already formatted)
        raise

    except Exception as e:
        # Unexpected error
        logger.error(f"❌ Unexpected error: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Upload failed. Please try again.",
        )


@router.get(
    "",
    response_model=InvoiceListResponse,
    status_code=status.HTTP_200_OK,
    responses={
        200: {"description": "List of user's invoices"},
        401: {"description": "Invalid or expired token"},
        422: {"description": "Invalid pagination parameters"},
        503: {"description": "Service temporarily unavailable"},
    },
)
async def list_invoices(
    page: int = 1,
    limit: int = 20,
    status_filter: Optional[str] = Query(None, alias="status"),
    current_user: User = Depends(get_current_user),
    firestore_service: FirestoreService = Depends(get_firestore_service),
):
    """
    List authenticated user's invoices with pagination

    Per EP8 Specification:
    - Returns only invoices belonging to authenticated user
    - Supports pagination (page, limit)
    - Supports status filtering (pending, processing, completed, failed)
    - Ordered by uploaded_at DESC (most recent first)

    Auth Required: Yes (Bearer token)
    Database: Firestore
    Task: SCRUM-40
    """

    try:
        # Get user_id from authenticated user (EP8 security requirement)
        user_id = str(current_user.id)

        logger.info(
            f"📋 Listing invoices for user {user_id} (page={page}, limit={limit}, status={status_filter})"
        )

        # Validate pagination parameters per EP8 spec
        if page < 1:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Page must be >= 1 and limit must be between 1 and 100",
            )

        if limit < 1 or limit > 100:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Page must be >= 1 and limit must be between 1 and 100",
            )

        # Call Firestore service to get invoices
        # Security: user_id from token, NEVER from request body (EP8 security note)
        result = firestore_service.list_invoices(
            user_id=user_id, page=page, limit=limit, status=status_filter
        )

        logger.info(f"✅ Found {result['total']} invoices for user {user_id}")

        return result

    except ValueError as e:
        # Validation error from service
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY, detail=str(e)
        )

    except HTTPException:
        # Re-raise HTTP exceptions
        raise

    except Exception as e:
        # Firestore connection error (503)
        logger.error(f"❌ List invoices error: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Service temporarily unavailable",
        )


# ============================================
# GET: Export Invoice as XML (TEIF 2026)
# ============================================

@router.get(
    "/{invoice_id}/export/xml",
    responses={
        200: {
            "description": "XML file downloaded",
            "content": {"application/xml": {}}
        },
        401: {"description": "Invalid or expired token"},
        404: {"description": "Invoice or OCR data not found"},
        503: {"description": "Service temporarily unavailable"},
    },
)
async def export_invoice_xml(
    invoice_id: str,
    current_user: User = Depends(get_current_user),
    firestore_service: FirestoreService = Depends(get_firestore_service),
):
    """
    Export invoice OCR data as a TEIF 2026 standard XML file.
    """
    try:
        user_id = str(current_user.id)
        logger.info(f"📤 Exporting XML for invoice {invoice_id} by user {user_id}")

        # Fetch invoice
        invoice = firestore_service.get_invoice(invoice_id=invoice_id, user_id=user_id)
        if not invoice:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND, detail="Invoice not found"
            )

        # Merge corrected data into OCR result if it exists to ensure accurate exports
        ocr_result = invoice.get("ocr_result") or {}
        if "corrected_ocr_data" in invoice and invoice["corrected_ocr_data"]:
            corrected_data = invoice["corrected_ocr_data"]
            for k, v in corrected_data.items():
                if k == "vendor":
                    ocr_result["vendor_name"] = v
                elif k == "buyer":
                    ocr_result["buyer_name"] = v
                else:
                    ocr_result[k] = v

        if not ocr_result:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND, detail="OCR data not found for this invoice"
            )

        # Construct XML String with safe fallbacks
        xml_content = f"""<?xml version="1.0" encoding="UTF-8"?>
<TunisianElectronicInvoice>
    <DocumentMetaData>
        <InvoiceID>{invoice_id}</InvoiceID>
        <GenerationDate>{ocr_result.get('invoice_date', 'Unknown')}</GenerationDate>
        <Standard>TEIF-2026-Ready</Standard>
    </DocumentMetaData>
    <Supplier>
        <CompanyName>{ocr_result.get('vendor_name', 'Unknown')}</CompanyName>
        <MatriculeFiscal>{ocr_result.get('matricule_fiscal', 'Unknown')}</MatriculeFiscal>
    </Supplier>
    <Customer>
        <BuyerName>{ocr_result.get('buyer_name', 'Unknown')}</BuyerName>
    </Customer>
    <FinancialTotals>
        <Currency>{ocr_result.get('currency', 'TND')}</Currency>
        <TotalTVA>{ocr_result.get('tva_amount', 0.0)}</TotalTVA>
        <TotalTTC>{ocr_result.get('total_amount', 0.0)}</TotalTTC>
    </FinancialTotals>
</TunisianElectronicInvoice>"""

        # Return Response as a downloadable file
        return Response(
            content=xml_content,
            media_type="application/xml",
            headers={"Content-Disposition": f'attachment; filename="invoice_{invoice_id}.xml"'}
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"❌ XML export error: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Service temporarily unavailable",
        )


@router.get(
    "/{invoice_id}",
    response_model=InvoiceDetailResponse,
    status_code=status.HTTP_200_OK,
    responses={
        200: {"description": "Invoice details"},
        401: {"description": "Invalid or expired token"},
        404: {"description": "Invoice not found"},
        503: {"description": "Service temporarily unavailable"},
    },
)
async def get_invoice(
    invoice_id: str,
    current_user: User = Depends(get_current_user),
    firestore_service: FirestoreService = Depends(get_firestore_service),
):
    """
    Get full details of a specific invoice

    Per EP9 Specification:
    - Returns invoice if it exists and belongs to authenticated user
    - Returns 404 if invoice doesn't exist OR belongs to another user
    - Includes file_url for downloading
    - Includes ocr_result when available

    Auth Required: Yes (Bearer token)
    Database: Firestore
    Task: SCRUM-42
    """

    try:
        # Get user_id from authenticated user
        user_id = str(current_user.id)

        logger.info(f"🔍 Getting invoice {invoice_id} for user {user_id}")

        # Get invoice from Firestore (includes ownership check)
        invoice = firestore_service.get_invoice(invoice_id=invoice_id, user_id=user_id)

        # Return 404 if not found or not owned (EP9 security requirement)
        if invoice is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND, detail="Invoice not found"
            )

        # Merge corrected data into OCR result (if corrections exist)
        if "corrected_ocr_data" in invoice and invoice["corrected_ocr_data"]:
            corrected_data = invoice["corrected_ocr_data"]
            logger.info(f"📋 Corrected OCR data found: {list(corrected_data.keys())}")
            logger.info(f"📋 Corrected data content: {corrected_data}")
            
            if "ocr_result" in invoice and invoice["ocr_result"]:
                logger.info(f"📋 Original OCR result keys: {list(invoice['ocr_result'].keys())}")
                
                # Normalize field names for merging
                # Backend schema uses different names than OCR result
                normalized_corrected = {}
                for k, v in corrected_data.items():
                    if k == "vendor":
                        normalized_corrected["vendor_name"] = v
                    elif k == "buyer":
                        normalized_corrected["buyer_name"] = v
                    else:
                        # Keep other fields as-is
                        normalized_corrected[k] = v
                
                logger.info(f"📋 Normalized corrected data: {normalized_corrected}")
                
                # Merge: corrected fields override original
                invoice["ocr_result"] = {
                    **invoice["ocr_result"],
                    **normalized_corrected,
                }
                logger.info(f"✅ Merged corrected data into OCR result: {list(normalized_corrected.keys())}")
                logger.info(f"📋 Merged OCR result: {invoice['ocr_result']}")
            else:
                # No original OCR, use corrected as OCR result (with normalization)
                normalized_corrected = {}
                for k, v in corrected_data.items():
                    if k == "vendor":
                        normalized_corrected["vendor_name"] = v
                    elif k == "buyer":
                        normalized_corrected["buyer_name"] = v
                    else:
                        normalized_corrected[k] = v
                        
                invoice["ocr_result"] = normalized_corrected
                logger.info(f"✅ No original OCR, using corrected data: {list(normalized_corrected.keys())}")

        logger.info(f"✅ Invoice retrieved: {invoice_id}")

        return invoice

    except HTTPException:
        # Re-raise HTTP exceptions
        raise

    except Exception as e:
        # Firestore error (503)
        logger.error(f"❌ Get invoice error: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Service temporarily unavailable",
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
        503: {"description": "Service temporarily unavailable"},
    },
)
async def delete_invoice(
    invoice_id: str,
    firestore_service: FirestoreService = Depends(get_firestore_service),
    storage_service: FirebaseStorageService = Depends(get_storage_service),
    current_user: User = Depends(get_current_user),
):
    user_id = str(current_user.id)
    logger.info(f"🗑️ Initiating deletion for invoice {invoice_id} by user {user_id}")

    # Step 1: Fetch the invoice document from Firestore.
    try:
        invoice_doc = await run_in_threadpool(
            firestore_service.get_invoice, invoice_id, user_id
        )
    except Exception as e:
        logger.error(f"❌ Error fetching invoice for deletion: {e}")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Service temporarily unavailable",
        )

    # Step 2: Verify ownership and existence. If not found, return 404.
    if not invoice_doc:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Invoice not found"
        )

    storage_path = invoice_doc.get("storage_path")

    # Step 3: Delete from Firebase Storage (with partial failure logic)
    if storage_path:
        try:
            await run_in_threadpool(storage_service.delete_invoice, storage_path)
        except Exception as e:
            logger.error(
                f"⚠️ Storage deletion failed for '{storage_path}' but proceeding with Firestore deletion. Error: {e}"
            )
            logger.warning(
                f"🚨 ORPHANED FILE (will be deleted from DB): {storage_path}"
            )
    else:
        logger.warning(
            f"⚠️ No storage path found for invoice {invoice_id}. Skipping Storage deletion."
        )

    # Step 4: Delete metadata from Firestore
    try:
        deleted = await run_in_threadpool(
            firestore_service.delete_invoice, invoice_id, user_id
        )
        if not deleted:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND, detail="Invoice not found"
            )
    except Exception as e:
        logger.error(
            f"❌ CRITICAL: Firestore delete failed for {invoice_id} after storage operation. Error: {e}"
        )
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Delete failed. Please try again.",
        )

    # Step 5: Return success response
    logger.info(f"✅ Invoice {invoice_id} deleted successfully")
    return InvoiceDeleteResponse(message="Invoice deleted successfully")


# ============================================
# PATCH: Update Invoice Corrected Data
# ============================================


@router.patch(
    "/{invoice_id}/data",
    response_model=InvoiceDataResponse,
    status_code=status.HTTP_200_OK,
    responses={
        200: {"description": "Invoice data updated successfully"},
        400: {"description": "Invalid data format"},
        401: {"description": "Invalid or expired token"},
        404: {"description": "Invoice not found"},
        422: {"description": "Validation error in request data"},
        503: {"description": "Service temporarily unavailable"},
    },
)
async def update_invoice_corrected_data(
    invoice_id: str,
    corrected_data: InvoiceDataUpdate,
    current_user: User = Depends(get_current_user),
    firestore_service: FirestoreService = Depends(get_firestore_service),
):
    """
    Update user-corrected OCR data for an invoice

    Per SCRUM-117: PATCH endpoint for user corrections
    Allows users to correct OCR extraction mistakes (vendor, dates, amounts, line items)

    Auth Required: Yes (Bearer token)
    Database: Firestore
    Task: SCRUM-117

    Args:
        invoice_id: UUID of the invoice to update
        corrected_data: InvoiceDataUpdate schema with corrected fields
        current_user: Authenticated user from token

    Returns:
        InvoiceDataResponse: Updated invoice with corrections applied
    """

    user_id = str(current_user.id)

    try:
        logger.info(
            f"🔧 User {user_id} correcting OCR data for invoice {invoice_id}"
        )

        # Convert Pydantic model to dict, excluding None values
        corrected_dict = corrected_data.model_dump(exclude_none=True)

        if not corrected_dict:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="No fields provided for update",
            )

        # Call Firestore service to update
        updated_invoice = await run_in_threadpool(
            firestore_service.update_invoice_data,
            invoice_id,
            user_id,
            corrected_dict,
        )

        # Check if invoice exists and belongs to user
        if updated_invoice is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Invoice not found or access denied",
            )

        logger.info(
            f"✅ Invoice {invoice_id} corrected successfully by user {user_id}"
        )

        # Prepare response
        response_data = {
            "invoice_id": updated_invoice.get("invoice_id"),
            "vendor": updated_invoice.get("corrected_ocr_data", {}).get("vendor"),
            "invoice_date": updated_invoice.get("corrected_ocr_data", {}).get(
                "invoice_date"
            ),
            "due_date": updated_invoice.get("corrected_ocr_data", {}).get("due_date"),
            "total_amount": updated_invoice.get("corrected_ocr_data", {}).get(
                "total_amount"
            ),
            "currency": updated_invoice.get("corrected_ocr_data", {}).get("currency"),
            "line_items": updated_invoice.get("corrected_ocr_data", {}).get(
                "line_items"
            ),
            "status": updated_invoice.get("status"),
            "processed_at": updated_invoice.get("processed_at"),
            "updated_at": updated_invoice.get("data_corrected_at"),
        }

        return InvoiceDataResponse(**response_data)

    except HTTPException:
        raise

    except ValueError as e:
        # Validation error from schema
        logger.warning(f"⚠️  Validation error: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=str(e),
        )

    except Exception as e:
        logger.error(f"❌ Error updating invoice data: {str(e)}")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Service temporarily unavailable",
        )
