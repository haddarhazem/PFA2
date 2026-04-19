import asyncio
import os
import re
from typing import Any
from app.utils.logger import logger
from fastapi.concurrency import run_in_threadpool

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

def extract_invoice_fields(markdown_text: str) -> dict:
    """
    Attempt to extract structured data from the raw OCR text using heuristics
    tailored for the Tunisian market (French terms, TND currency, Matricule Fiscal).
    """
    def clean_amount(val_str: str) -> float:
        try:
            # Extract the numeric part (handling spaces, commas, and dots) safely
            match = re.search(r'(\d[\d\s]*[.,]\d+|\d+)', str(val_str))
            if not match:
                return 0.0
            # Remove spaces and replace comma with dot
            clean_str = re.sub(r'\s+', '', match.group(1)).replace(',', '.')
            return float(clean_str)
        except ValueError:
            return 0.0

    # 1. Extract Total Amount
    total_amount = 0.0
    total_match = re.search(r"(?i)(?:total ttc|net [àa] payer|total [àa] payer|montant ttc|total)[\s\S]{0,15}?([\d\s]+[.,]\d{2,3})", markdown_text)
    if total_match:
        total_amount = clean_amount(total_match.group(1))

    # 2. Extract TVA Amount
    tva_amount = 0.0
    tva_match = re.search(r"(?i)(?:tva)[\s\S]{0,10}?([\d\s]+[.,]\d{2,3})", markdown_text)
    if tva_match:
        tva_amount = clean_amount(tva_match.group(1))

    # 3. Extract Invoice Date
    invoice_date = "Unknown"
    date_match = re.search(r"(?i)(?:date|le|facture du)[\s]*[:\-]?[\s]*(\d{2,4}[-/.]\d{1,2}[-/.]\d{2,4})", markdown_text)
    if date_match:
        invoice_date = date_match.group(1)

    # 4. Extract Matricule Fiscal
    matricule_fiscal = "Unknown"
    mf_match = re.search(r"(?i)(?:m\.?f\.?|matricule fiscal|n[°o]?[\s]*de[\s]*tva|n[°o]?[\s]*tva)[\s]*[:\-]?[\s]*([A-Z0-9/\\\-]+)", markdown_text)
    if mf_match:
        matricule_fiscal = mf_match.group(1)

    # 5. Extract Client / Buyer Name
    buyer_name = "Unknown"
    buyer_match = re.search(r"(?i)(?:client|doit [àa]|factur[ée] [àa]|destinataire)[\s]*[:\-]?[\s]*([^\n]+)", markdown_text)
    if buyer_match:
        buyer_name = buyer_match.group(1).strip()[:50]

    # 6. Extract Vendor Name (Heuristic: First non-empty line is often the vendor)
    vendor_name = "Unknown Vendor"
    lines = [line.strip() for line in markdown_text.split("\n") if line.strip() and not line.startswith(('#', '|', '-')) and "<!--" not in line]
    if lines:
        vendor_name = lines[0][:50]  # Take first valid line, max 50 chars

    # 7. Extract Line Items (Markdown Table Parsing)
    line_items = []
    
    # Find all lines that look like markdown table rows
    table_rows = [line.strip() for line in markdown_text.split("\n") if line.count('|') >= 2]
    
    headers = []
    col_mapping = {}
    
    for line in table_rows:
        clean_line = line.strip().strip('|')
        cols = [c.strip() for c in clean_line.split('|')]
        
        # Skip separator lines (e.g., |---|---|)
        if all(re.match(r'^[-: ]+$', c) for c in cols if c):
            continue
            
        # Detect headers based on keywords
        if not headers:
            is_header = False
            for i, col in enumerate(cols):
                col_lower = col.lower()
                if re.search(r'(?i)(d[ée]signation|description|article|produit|libell[ée])', col_lower):
                    col_mapping[i] = 'description'
                    is_header = True
                elif re.search(r'(?i)(qt[ée]|quantit[ée]|qty|q\.?)', col_lower) and not re.search(r'(?i)(qualit[ée])', col_lower):
                    col_mapping[i] = 'quantity'
                    is_header = True
                elif re.search(r'(?i)(p\.?u\.?|prix unitaire|unit|prix)', col_lower) and not re.search(r'(?i)(total)', col_lower):
                    col_mapping[i] = 'unit_price'
                    is_header = True
                elif re.search(r'(?i)(total|montant|ht|ttc)', col_lower) and not re.search(r'(?i)(tva)', col_lower):
                    col_mapping[i] = 'total_price'
                    is_header = True
            
            if is_header:
                headers = cols
            continue
            
        # Process data rows
        if headers and col_mapping:
            item = {"description": "", "quantity": 1.0, "unit_price": 0.0, "total_price": 0.0}
            valid_item = False
            
            for i, col in enumerate(cols):
                if i in col_mapping:
                    key = col_mapping[i]
                    if key == 'description':
                        item[key] = col
                        if col: valid_item = True
                    else:
                        item[key] = clean_amount(col)
                        
            # Filter out sub-total rows mistakenly placed inside tables
            is_total_row = re.search(r'(?i)(total|tva|net [àa] payer)', item['description'])
            if valid_item and item['description'] and not is_total_row:
                line_items.append(item)

    return {
        "vendor_name": vendor_name,
        "buyer_name": buyer_name,
        "matricule_fiscal": matricule_fiscal,
        "total_amount": total_amount,
        "tva_amount": tva_amount,
        "invoice_date": invoice_date,
        "currency": "TND",
        "line_items": line_items,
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
        
        # STEP 4: Structure the OCR Result
        logger.info("📊 Structuring extracted data...")
        extracted_data = extract_invoice_fields(minified_content)
        
        ocr_result = {
            "vendor_name": extracted_data["vendor_name"],
            "buyer_name": extracted_data["buyer_name"],
            "matricule_fiscal": extracted_data["matricule_fiscal"],
            "total_amount": extracted_data["total_amount"],
            "tva_amount": extracted_data["tva_amount"],
            "invoice_date": extracted_data["invoice_date"],
            "currency": extracted_data["currency"],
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