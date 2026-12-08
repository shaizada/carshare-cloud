"""fines-service: штрафы по бронированиям. Проверяет бронирование через booking-service (REST)."""
import os

import httpx
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel

from .db import run
from .log import get_logger

log = get_logger()
app = FastAPI(title="fines-service")
BOOKING_URL = os.getenv("BOOKING_URL", "http://booking-service:8000")

FINE_AMOUNTS = {"speeding": 20000, "parking": 10000, "damage": 50000, "late_return": 5000}

SCHEMA = """
CREATE TABLE IF NOT EXISTS fines (
  id SERIAL PRIMARY KEY,
  booking_id INT NOT NULL,
  kind TEXT NOT NULL,
  amount NUMERIC(12,2) NOT NULL,
  comment TEXT,
  paid BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
"""


class FineIn(BaseModel):
    booking_id: int
    kind: str
    comment: str | None = None


def fine_amount(kind: str) -> int:
    if kind not in FINE_AMOUNTS:
        raise ValueError(f"unknown fine kind: {kind}")
    return FINE_AMOUNTS[kind]


@app.on_event("startup")
def init_schema():
    try:
        run(SCHEMA, fetch=None)
    except Exception as exc:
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


@app.post("/fines", status_code=201)
def create_fine(f: FineIn):
    try:
        amount = fine_amount(f.kind)
    except ValueError as exc:
        raise HTTPException(422, str(exc))
    try:
        r = httpx.get(f"{BOOKING_URL}/bookings/{f.booking_id}", timeout=5)
    except httpx.HTTPError as exc:
        log.error("booking-service unreachable: %s", exc)
        raise HTTPException(502, "booking-service unavailable")
    if r.status_code == 404:
        raise HTTPException(404, "booking not found")
    return run("INSERT INTO fines(booking_id,kind,amount,comment) VALUES (%s,%s,%s,%s) RETURNING *",
               (f.booking_id, f.kind, amount, f.comment), "one")


@app.get("/fines")
def list_fines(booking_id: int | None = None):
    if booking_id is not None:
        return run("SELECT * FROM fines WHERE booking_id=%s ORDER BY id DESC", (booking_id,))
    return run("SELECT * FROM fines ORDER BY id DESC LIMIT 100")


@app.post("/fines/{fine_id}/pay")
def pay(fine_id: int):
    row = run("UPDATE fines SET paid=TRUE WHERE id=%s AND paid=FALSE RETURNING *", (fine_id,), "one")
    if not row:
        raise HTTPException(409, "fine not found or already paid")
    return row
