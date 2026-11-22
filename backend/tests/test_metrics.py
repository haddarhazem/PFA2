"""Tests for the Prometheus /metrics endpoint and pipeline business metrics."""

import asyncio
from unittest.mock import MagicMock

from fastapi.testclient import TestClient

from app.main import app
from app.services.ocr_service import process_invoice_task
from app.utils.metrics import INVOICES_IN_PROGRESS, INVOICES_PROCESSED


def _sample(name: str, labels: dict | None = None) -> float:
    """Read the current value of a metric sample from the default registry."""
    from prometheus_client import REGISTRY

    return REGISTRY.get_sample_value(name, labels or {}) or 0.0


def test_metrics_endpoint_exposes_prometheus_format():
    client = TestClient(app)

    response = client.get("/metrics")

    assert response.status_code == 200
    assert "text/plain" in response.headers["content-type"]
    assert "invoices_processed_total" in response.text
    assert "invoice_processing_seconds" in response.text


def test_metrics_endpoint_is_hidden_from_openapi():
    client = TestClient(app)

    paths = client.get("/openapi.json").json()["paths"]

    assert "/metrics" not in paths


def test_failed_pipeline_increments_failed_counter_and_resets_gauge():
    firestore = MagicMock()
    storage = MagicMock()
    storage.download_to_temp.side_effect = RuntimeError("storage down")

    failed_before = _sample("invoices_processed_total", {"status": "failed"})
    completed_before = _sample("invoices_processed_total", {"status": "completed"})

    asyncio.run(
        process_invoice_task(
            invoice_id="inv-1",
            user_id="user-1",
            storage_path="invoices/user-1/inv-1.pdf",
            firestore_service=firestore,
            storage_service=storage,
        )
    )

    assert _sample("invoices_processed_total", {"status": "failed"}) == failed_before + 1
    assert (
        _sample("invoices_processed_total", {"status": "completed"})
        == completed_before
    )
    assert INVOICES_IN_PROGRESS._value.get() == 0
    # The invoice is still marked as failed in Firestore
    firestore.update_invoice.assert_called_with("inv-1", "user-1", {"status": "failed"})
