"""
Prometheus metrics for the invoice pipeline.

HTTP metrics (request count, latency, status codes) are added automatically
by prometheus-fastapi-instrumentator in app/main.py. The metrics below track
business-level behaviour that generic HTTP metrics cannot see, because
invoice processing runs in a background task after the API has responded.

Scraped by Prometheus at GET /metrics (internal network only, blocked in NGINX).
"""

from prometheus_client import Counter, Gauge, Histogram

# Buckets sized around NFR-PERF-01 (30-90 s per invoice on the server)
_PIPELINE_BUCKETS = (5, 10, 20, 30, 45, 60, 90, 120, 180, 300)
_LLM_BUCKETS = (0.5, 1, 2, 3, 5, 8, 13, 20, 30, 60)

INVOICES_PROCESSED = Counter(
    "invoices_processed_total",
    "Invoices that finished background processing, by outcome.",
    ["status"],  # completed | failed
)

# Pre-create both series so dashboards and alerts show 0, not "No data",
# before the first invoice is processed.
for _status in ("completed", "failed"):
    INVOICES_PROCESSED.labels(status=_status)

INVOICE_PROCESSING_SECONDS = Histogram(
    "invoice_processing_seconds",
    "End-to-end background processing time (download + Docling + LLM + save).",
    buckets=_PIPELINE_BUCKETS,
)

LLM_EXTRACTION_SECONDS = Histogram(
    "llm_extraction_seconds",
    "Time spent waiting for the Groq LLM structured extraction.",
    buckets=_LLM_BUCKETS,
)

INVOICES_IN_PROGRESS = Gauge(
    "invoices_in_progress",
    "Invoices currently being processed by background tasks.",
)
