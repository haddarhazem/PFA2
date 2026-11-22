# syntax=docker/dockerfile:1

# ════════════════════════════════════════════
# Stage 1: builder (compilers + pip, discarded)
# ════════════════════════════════════════════
FROM python:3.11-slim AS builder

ENV PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

RUN apt-get update \
    && apt-get install -y --no-install-recommends gcc \
    && rm -rf /var/lib/apt/lists/*

# Isolated virtualenv that is copied as-is into the runtime stage
RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"

# CPU-only PyTorch: the server has no GPU, and the default wheel
# pulls several GB of NVIDIA CUDA libraries we never use.
RUN pip install --upgrade pip \
    && pip install torch==2.13.0 torchvision==0.28.0 \
       --index-url https://download.pytorch.org/whl/cpu

COPY requirements.txt .
RUN pip install -r requirements.txt


# ════════════════════════════════════════════
# Stage 2: runtime (minimal, non-root)
# ════════════════════════════════════════════
FROM python:3.11-slim AS runtime

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH="/opt/venv/bin:$PATH" \
    HOME=/app \
    HF_HOME=/app/.cache/huggingface

# Shared libraries needed by OpenCV / Docling OCR at runtime only
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       libgl1 \
       libglib2.0-0 \
       tesseract-ocr \
       tesseract-ocr-fra \
    && rm -rf /var/lib/apt/lists/*

# Unprivileged user: the API never runs as root
RUN groupadd --system app \
    && useradd --system --gid app --home-dir /app --shell /usr/sbin/nologin app

WORKDIR /app

COPY --from=builder /opt/venv /opt/venv
COPY --chown=app:app . .

# Writable dirs: avatars, model caches (Hugging Face / Docling),
# and RapidOCR's model folder, which it writes inside its package.
RUN mkdir -p /app/static/avatars /app/.cache \
             /opt/venv/lib/python3.11/site-packages/rapidocr/models \
    && chown -R app:app /app/static /app/.cache \
             /opt/venv/lib/python3.11/site-packages/rapidocr/models

USER app

EXPOSE 8000

# Used by `docker compose` and by the CD pipeline to gate deployments.
# /api/v1/health also checks the PostgreSQL connection.
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD python -c "import sys, urllib.request; sys.exit(0 if urllib.request.urlopen('http://127.0.0.1:8000/api/v1/health', timeout=4).status == 200 else 1)"

# Production server: no --reload; trust X-Forwarded-* only from local NGINX
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--proxy-headers", "--forwarded-allow-ips=127.0.0.1"]
