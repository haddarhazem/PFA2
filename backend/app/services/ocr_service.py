import asyncio
import os
from typing import Any
from app.utils.logger import logger
from fastapi.concurrency import run_in_threadpool

async def process_invoice_task(
    invoice_id: str,
    user_id: str,
    storage_path: str,
    firestore_service: Any,  # Type hinted as Any until we import it safely
    storage_service: Any,
):
    """
    Background task to process an uploaded invoice using Docling.
    This runs asynchronously after the API has already returned 201 Created.
    """
    logger.info("🚀 Starting background processing for invoice: %s (User: %s)", invoice_id, user_id)
    
    try:
        # STEP 1: Update status to 'processing'
        logger.info("🔄 Updating status to 'processing' for %s", invoice_id)
        await run_in_threadpool(
            firestore_service.update_invoice, invoice_id, user_id, {"status": "processing"}
        )
        
        # STEP 2: Download file to a temporary local path
        logger.info("📥 Downloading file from storage: %s", storage_path)
        temp_file_path = await run_in_threadpool(
            storage_service.download_to_temp, storage_path
        )
        
        # STEP 3: Parse with Docling
        logger.info("🧠 Parsing document with Docling...")
        
        def parse_with_docling(file_path):
            # Importing here to prevent loading massive AI models on server startup
            from docling.document_converter import DocumentConverter
            converter = DocumentConverter()
            result = converter.convert(file_path)
            return result.document.export_to_markdown()
            
        markdown_content = await run_in_threadpool(parse_with_docling, temp_file_path)
        
        # Clean up temp file immediately after parsing
        if os.path.exists(temp_file_path):
            os.remove(temp_file_path)
            logger.info("🗑️ Cleaned up temporary file: %s", temp_file_path)
        
        # STEP 4: Structure the OCR Result
        ocr_result = {
            "vendor_name": "Extracted via Docling", # Placeholder for structured data
            "total_amount": 0.0,
            "invoice_date": "2023-01-01",
            "currency": "USD",
            "raw_text": markdown_content[:1000] # Storing a snippet to avoid giant payloads
        }
        
        # STEP 5: Save results and update status to 'completed'
        logger.info("✅ OCR complete! Updating status to 'completed' for %s", invoice_id)
        await run_in_threadpool(
            firestore_service.update_invoice, 
            invoice_id, 
            user_id, 
            {"status": "completed", "ocr_result": ocr_result}
        )
        
    except Exception as e:
        logger.error("❌ Background processing failed for %s: %s", invoice_id, str(e))
        # Update status to 'failed' if something goes wrong
        await run_in_threadpool(
            firestore_service.update_invoice, invoice_id, user_id, {"status": "failed"}
        )