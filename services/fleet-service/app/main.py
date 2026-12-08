"""fleet-service: автопарк, статусы авто, presigned URL для фото осмотра, результаты AI-осмотров."""
import os
import re

import boto3
from botocore.client import Config
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field

from .db import run
from .log import get_logger

log = get_logger()
app = FastAPI(title="fleet-service")

SCHEMA = """
CREATE TABLE IF NOT EXISTS cars (
  id SERIAL PRIMARY KEY,
  plate TEXT UNIQUE NOT NULL,
  model TEXT NOT NULL,
  price_per_hour NUMERIC(10,2) NOT NULL CHECK (price_per_hour > 0),
  status TEXT NOT NULL DEFAULT 'available'
    CHECK (status IN ('available','booked','maintenance')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS inspections (
  id SERIAL PRIMARY KEY,
  car_id INT NOT NULL,
  booking_id INT NOT NULL,
  phase TEXT NOT NULL CHECK (phase IN ('before','after')),
  object_key TEXT NOT NULL,
  plate_text TEXT,
  plate_match BOOLEAN,
  quality_ok BOOLEAN,
  needs_review BOOLEAN,
  raw JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
"""
PLATE_RE = re.compile(r"^[A-Za-z0-9-]{4,12}$")


class CarIn(BaseModel):
    plate: str
    model: str
    price_per_hour: float = Field(gt=0)


class StatusIn(BaseModel):
    status: str = Field(pattern="^(available|booked|maintenance)$")


class UploadIn(BaseModel):
    booking_id: int
    phase: str = Field(pattern="^(before|after)$")


def s3():
    return boto3.client(
        "s3",
        endpoint_url="https://storage.yandexcloud.net",
        region_name="ru-central1",
        aws_access_key_id=os.environ["S3_ACCESS_KEY"],
        aws_secret_access_key=os.environ["S3_SECRET_KEY"],
        config=Config(signature_version="s3v4"),
    )


@app.on_event("startup")
def init_schema():
    try:
        run(SCHEMA, fetch=None)
    except Exception as exc:  # БД может быть ещё недоступна — readiness это покажет
        log.error("schema init failed: %s", exc)


@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/ready")
def ready():
    try:
        run("SELECT 1", fetch="one")
    except Exception as exc:
        log.error("db not ready: %s", exc)
        raise HTTPException(503, "db unavailable")
    return {"status": "ready"}


@app.post("/cars", status_code=201)
def create_car(car: CarIn):
    if not PLATE_RE.match(car.plate):
        raise HTTPException(422, "invalid plate")
    row = run(
        "INSERT INTO cars(plate, model, price_per_hour) VALUES (%s,%s,%s) "
        "ON CONFLICT (plate) DO NOTHING RETURNING *",
        (car.plate.upper(), car.model, car.price_per_hour), "one")
    if row is None:
        raise HTTPException(409, "plate already exists")
    return row


@app.get("/cars")
def list_cars(status: str | None = None):
    if status:
        return run("SELECT * FROM cars WHERE status=%s ORDER BY id", (status,))
    return run("SELECT * FROM cars ORDER BY id")


@app.get("/cars/{car_id}")
def get_car(car_id: int):
    row = run("SELECT * FROM cars WHERE id=%s", (car_id,), "one")
    if not row:
        raise HTTPException(404, "car not found")
    return row


@app.patch("/cars/{car_id}/status")
def set_status(car_id: int, body: StatusIn):
    row = run("UPDATE cars SET status=%s WHERE id=%s RETURNING *", (body.status, car_id), "one")
    if not row:
        raise HTTPException(404, "car not found")
    return row


@app.post("/cars/{car_id}/reserve")
def reserve(car_id: int):
    """Атомарная резервация: вызывается booking-service по REST."""
    row = run("UPDATE cars SET status='booked' WHERE id=%s AND status='available' RETURNING *",
              (car_id,), "one")
    if not row:
        raise HTTPException(409, "car is not available")
    return row


@app.post("/cars/{car_id}/release")
def release(car_id: int):
    row = run("UPDATE cars SET status='available' WHERE id=%s AND status='booked' RETURNING *",
              (car_id,), "one")
    if not row:
        raise HTTPException(409, "car is not booked")
    return row


@app.post("/cars/{car_id}/inspection-upload-url")
def upload_url(car_id: int, body: UploadIn):
    """Presigned PUT URL в бакет raw-uploads. Загрузка файла запускает Cloud Function (Vision API)."""
    if not run("SELECT 1 FROM cars WHERE id=%s", (car_id,), "one"):
        raise HTTPException(404, "car not found")
    key = f"inspections/{car_id}/{body.booking_id}/{body.phase}.jpg"
    url = s3().generate_presigned_url(
        "put_object",
        Params={"Bucket": os.environ["RAW_BUCKET"], "Key": key, "ContentType": "image/jpeg"},
        ExpiresIn=600)
    return {"url": url, "key": key, "expires_in": 600}


@app.get("/cars/{car_id}/inspections")
def inspections(car_id: int):
    return run("SELECT id, booking_id, phase, plate_text, plate_match, quality_ok, needs_review, "
               "created_at FROM inspections WHERE car_id=%s ORDER BY id DESC", (car_id,))
