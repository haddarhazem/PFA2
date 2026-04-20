# ── Base Image ──
FROM python:3.11-slim

# ── Set Working Directory ──
WORKDIR /app

# ── Environment Variables ──
ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1

# ── Install System Dependencies ──
RUN apt-get update && apt-get install -y \
    gcc \
    libpq-dev \
    curl \
    libgl1 \
    libglib2.0-0 \
    tesseract-ocr \
    tesseract-ocr-fra \
    && rm -rf /var/lib/apt/lists/*

# ── Install Python Dependencies ──
COPY requirements.txt .
RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir -r requirements.txt

# ── Copy Application Code ──
COPY . .

# ── Create Static Directory for Avatars ──
RUN mkdir -p /app/static/avatars

# ── Expose Port ──
EXPOSE 8000

# ── Run FastAPI with Uvicorn ──
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--reload"]
