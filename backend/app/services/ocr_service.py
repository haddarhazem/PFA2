import asyncio
import os
import re
from typing import Any
from app.utils.logger import logger
from fastapi.concurrency import run_in_threadpool
from app.services.llm_service import LLMService

def minify_docling_output(text: str) -> str:
    """
    Pre-process Docling markdown to reduce LLM token usage.
    Removes image links, standard URLs, and empty markdown table separators.
    """
    if not text:
        return ""
    # Remove image markdown ![alt](url)
    text = re.sub(r'!\[.*?\]\(.*?\)', '', text)
    # Remove standard links but keep the text [text](url) -> text
    text = re.sub(r'\[([^\]]+)\]\(.*?\)', r'\1', text)
    # Remove markdown table separator rows (e.g., |---|---| )
    text = re.sub(r'\|[-: |]+\|', '', text)
    # Collapse consecutive newlines to a maximum of two
    text = re.sub(r'\n{3,}', '\n\n', text)
    return text.strip()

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
            from docling.document_converter import DocumentConverter, PdfFormatOption, ImageFormatOption
            from docling.datamodel.pipeline_options import PipelineOptions, OcrOptions
            from docling.datamodel.base_models import InputFormat

            # Optimize AI model: Restrict OCR to French only for the Tunisian market
            pipeline_options = PipelineOptions()
            pipeline_options.ocr_options = OcrOptions(lang=["fr"])

            converter = DocumentConverter(
                allowed_formats=[InputFormat.PDF, InputFormat.IMAGE],
                format_options={
                    InputFormat.PDF: PdfFormatOption(pipeline_options=pipeline_options),
                    InputFormat.IMAGE: ImageFormatOption(pipeline_options=pipeline_options),
                }
            )
            result = converter.convert(file_path)
            return result.document.export_to_markdown()
            
        markdown_content = await run_in_threadpool(parse_with_docling, temp_file_path)
        
        # Clean up temp file immediately after parsing
        if os.path.exists(temp_file_path):
            os.remove(temp_file_path)
            logger.info("🗑️ Cleaned up temporary file: %s", temp_file_path)
        
        # Pre-process the markdown to reduce LLM tokens
        minified_content = minify_docling_output(markdown_content)
        estimated_tokens = len(minified_content) // 4
        logger.info("📏 Estimated LLM tokens for invoice %s: ~%d", invoice_id, estimated_tokens)
        
        # STEP 4: Structure the OCR Result using LangChain & Groq
        logger.info("📊 Structuring extracted data with LangChain/Groq...")
        
        try:
            llm_service = LLMService()
            # run_in_threadpool prevents the synchronous LCEL invoke from blocking the FastAPI event loop
            extracted_data = await run_in_threadpool(
                llm_service.extract_invoice_data, minified_content
            )
        except Exception as e:
            error_msg = str(e).lower()
            if "429" in error_msg or "rate limit" in error_msg:
                logger.error("🚨 Groq API Rate Limit exceeded for invoice %s: %s", invoice_id, e)
            elif "timeout" in error_msg:
                logger.error("🚨 Groq API Timeout for invoice %s: %s", invoice_id, e)
            else:
                logger.error("❌ LLM Extraction failed for invoice %s: %s", invoice_id, e)
            raise e  # Re-raising triggers the outer try/except to safely mark status as 'failed'
        
        ocr_result = {
            "vendor_name": extracted_data.get("vendor_name", "Unknown Vendor"),
            "buyer_name": extracted_data.get("buyer_name", "Unknown"),
            "matricule_fiscal": extracted_data.get("matricule_fiscal", "Unknown"),
            "total_amount": extracted_data.get("total_amount", 0.0),
            "tva_amount": extracted_data.get("tva_amount", 0.0),
            "invoice_date": extracted_data.get("invoice_date", "Unknown"),
            "due_date": extracted_data.get("due_date", "Unknown"),
            "currency": extracted_data.get("currency", "TND"),
            "line_items": extracted_data.get("line_items", []),
            "raw_text": minified_content[:2000]  # Storing a snippet to avoid giant payloads
        }
        
        # STEP 5: Save results and update status to 'completed'
        logger.info("✅ OCR complete! Updating status to 'completed' for %s", invoice_id)
        await run_in_threadpool(
            firestore_service.update_invoice, 
            invoice_id, 
            user_id, 
            {
                "status": "completed", 
                "classification": "invoice", 
                "ocr_result": ocr_result
            }
        )
        
    except Exception as e:
        logger.error("❌ Background processing failed for %s: %s", invoice_id, str(e))
        # Update status to 'failed' if something goes wrong
        await run_in_threadpool(
            firestore_service.update_invoice, invoice_id, user_id, {"status": "failed"}
        )