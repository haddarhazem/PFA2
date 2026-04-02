import asyncio
import os
import re
from typing import Any
from app.utils.logger import logger
from fastapi.concurrency import run_in_threadpool

def extract_invoice_fields(markdown_text: str) -> dict:
    """
    Attempt to extract structured data from the raw OCR text using heuristics
    tailored for the Tunisian market (French terms, TND currency, Matricule Fiscal).
    """
    def clean_amount(val_str: str) -> float:
        try:
            # Remove spaces and replace comma with dot (e.g., "1 200,500" -> 1200.500)
            clean_str = re.sub(r'\s+', '', val_str).replace(',', '.')
            return float(clean_str)
        except ValueError:
            return 0.0

    # 1. Extract Total Amount (Total TTC, Net à payer)
    total_amount = 0.0
    total_match = re.search(r"(?i)(?:total ttc|net [àa] payer|total [àa] payer|total|montant ttc|montant)[\s]*[:\-]?[\s]*(?:tnd|dt|d)?[\s]*([\d\s]+[.,]\d{2,3})", markdown_text)
    if total_match:
        total_amount = clean_amount(total_match.group(1))

    # 2. Extract TVA Amount (Taxe sur la Valeur Ajoutée)
    tva_amount = 0.0
    tva_match = re.search(r"(?i)(?:total tva|montant tva|tva)[\s]*[:\-]?[\s]*(?:tnd|dt|d)?[\s]*([\d\s]+[.,]\d{2,3})", markdown_text)
    if tva_match:
        tva_amount = clean_amount(tva_match.group(1))

    # 3. Extract Invoice Date
    invoice_date = "Unknown"
    date_match = re.search(r"(?i)(?:date|le|date de facture|facture du)[\s]*[:\-]?[\s]*(\d{1,2}[-/.]\d{1,2}[-/.]\d{2,4})", markdown_text)
    if date_match:
        invoice_date = date_match.group(1)

    # 4. Extract Matricule Fiscal (MF)
    matricule_fiscal = "Unknown"
    mf_match = re.search(r"(?i)(?:m\.f|mf|matricule fiscal|m\.f\.)[\s]*[:\-]?[\s]*([A-Z0-9/\\\-]+)", markdown_text)
    if mf_match:
        matricule_fiscal = mf_match.group(1)

    # 5. Extract Client / Buyer Name
    buyer_name = "Unknown"
    buyer_match = re.search(r"(?i)(?:client|doit [àa]|factur[ée] [àa]|[àa] l'attention de)[\s]*[:\-]?[\s]*([^\n]+)", markdown_text)
    if buyer_match:
        buyer_name = buyer_match.group(1).strip()[:50]

    # 6. Extract Vendor Name (Heuristic: First non-empty line is often the vendor)
    vendor_name = "Unknown Vendor"
    lines = [line.strip() for line in markdown_text.split("\n") if line.strip() and not line.startswith(('#', '|', '-'))]
    if lines:
        vendor_name = lines[0][:50]  # Take first valid line, max 50 chars

    return {
        "vendor_name": vendor_name,
        "buyer_name": buyer_name,
        "matricule_fiscal": matricule_fiscal,
        "total_amount": total_amount,
        "tva_amount": tva_amount,
        "invoice_date": invoice_date,
        "currency": "TND",
    }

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
        logger.info("📊 Structuring extracted data...")
        extracted_data = extract_invoice_fields(markdown_content)
        
        ocr_result = {
            "vendor_name": extracted_data["vendor_name"],
            "buyer_name": extracted_data["buyer_name"],
            "matricule_fiscal": extracted_data["matricule_fiscal"],
            "total_amount": extracted_data["total_amount"],
            "tva_amount": extracted_data["tva_amount"],
            "invoice_date": extracted_data["invoice_date"],
            "currency": extracted_data["currency"],
            "raw_text": markdown_content[:2000] # Storing a snippet to avoid giant payloads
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