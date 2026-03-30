FROM python:3.11-slim

WORKDIR /app

# Install dependencies
COPY requirements.txt .
RUN apt-get update && apt-get install -y sqlite3 && rm -rf /var/lib/apt/lists/*
RUN pip install --no-cache-dir -r requirements.txt

# Copy Flask app code
COPY app.py .

# Copy templates and static files
COPY templates ./templates

# Create data directory for SQLite
RUN mkdir /data

EXPOSE 5000
CMD ["gunicorn", "--workers", "1", "--threads", "1", "-b", "0.0.0.0:5000", "app:app"]

