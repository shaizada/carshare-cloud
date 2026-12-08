# ---- stage 1: build dependencies ----
FROM python:3.12-slim AS builder
WORKDIR /w
COPY requirements.txt .
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt

# ---- stage 2: minimal runtime ----
FROM python:3.12-slim
ENV PYTHONUNBUFFERED=1
RUN useradd -r -u 10001 app
COPY --from=builder /install /usr/local
WORKDIR /srv
COPY app ./app
USER 10001
EXPOSE 8000
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
