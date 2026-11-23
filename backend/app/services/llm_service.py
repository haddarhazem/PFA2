import os
import time
from typing import Dict, Any
from langchain_groq import ChatGroq
from langchain_core.prompts import PromptTemplate
from app.config import settings
from app.schemas.llm import LLMInvoiceExtraction
from app.utils.logger import logger
from app.utils.metrics import LLM_EXTRACTION_SECONDS

class LLMService:
    """
    Service for interacting with Groq via LangChain to extract 
    structured JSON data from unstructured OCR Markdown.
    """
    def __init__(self):
        # 1. Load the system prompt from the external text file
        prompt_path = os.path.join(os.path.dirname(__file__), "..", "prompts", "invoice_extraction.txt")
        try:
            with open(prompt_path, "r", encoding="utf-8") as f:
                self.system_prompt = f.read()
        except Exception as e:
            logger.error(f"❌ Failed to load invoice extraction prompt: {e}")
            self.system_prompt = "Extract invoice data into JSON." # Safe fallback

        # 2. Initialize the Groq LLM
        # Temperature is set to 0.0 to prevent creative hallucinations and ensure deterministic output
        self.llm = ChatGroq(
            api_key=settings.GROQ_API_KEY, 
            model_name=settings.LLM_MODEL,
            temperature=0.0,
            max_retries=2,
            verbose=True,
        )

        # 3. Bind our highly-optimized Pydantic schema to force pure JSON output.
        # json_schema uses Groq's native structured outputs: models such as
        # gpt-oss answer with JSON directly and reject forced tool calls.
        self.structured_llm = self.llm.with_structured_output(
            LLMInvoiceExtraction, method="json_schema"
        )

    def extract_invoice_data(self, markdown_text: str) -> Dict[str, Any]:
        try:
            # Combine the system rules with the actual document text
            prompt_template = PromptTemplate.from_template(
                "{system_prompt}\n\n{markdown_text}"
            )
            
            # Build the LangChain execution chain (LCEL)
            chain = prompt_template | self.structured_llm

            logger.info(f"🧠 Sending {len(markdown_text)} chars to Groq ({settings.LLM_MODEL})...")
            start_time = time.time()
            result: LLMInvoiceExtraction = chain.invoke({
                "system_prompt": self.system_prompt,
                "markdown_text": markdown_text
            })
            elapsed_time = time.time() - start_time
            LLM_EXTRACTION_SECONDS.observe(elapsed_time)
            logger.info(f"⏱️ Groq LLM extraction completed in {elapsed_time:.2f} seconds.")
            return result.model_dump(exclude_none=True)
            
        except Exception as e:
            logger.error(f"❌ LLM Extraction failed: {str(e)}")
            raise