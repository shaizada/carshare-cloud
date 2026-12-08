"""booking-service: бронирование авто. Обращается к fleet-service по REST."""
import os

import httpx
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field

from .db import run
from .log import get_logger

log = get_logger()
app = FastAPI(title="booking-service")
FLEET_URL = os.getenv("FLEET_URL", "http://fleet-service:8000")

SCHEMA = """
CREATE TABLE IF NOT EXISTS bookings (
  id SERIAL PRIMARY KEY,
  car_id INT NOT NULL,
  user_id INT NOT NULL,
  hours INT NOT NULL CHECK (hours > 0),
  total_price NUMERIC(12,2) NOT NULL,
  status TEXT NOT NULL DEFAULT 'reserved' CHECK (status IN ('reserved','finished','cancelled')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  finished_at TIMESTAMPTZ
);
"""


class BookingIn(BaseModel):
    car_id: int
    user_id: int
    hours: int = Field(gt=0, le=720)


def calc_price(hours: int, price_per_hour: float) -> float:
    """Скидка 10% при аренде от 24 часов."""
    total = hours * price_per_hour
    if hours >= 24:
        total *= 0.9
    return round(total, 2)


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


@app.post("/bookings", status_code=201)
def create_booking(b: BookingIn):
    try:
        r = httpx.post(f"{FLEET_URL}/cars/{b.car_id}/reserve", timeout=5)
    except httpx.HTTPError as exc:
        log.error("fleet-service unreachable: %s", exc)
        raise HTTPException(502, "fleet-service unavailable")
    if r.status_code != 200:
        raise HTTPException(r.status_code, r.json().get("detail", "reserve failed"))
    price = calc_price(b.hours, float(r.json()["price_per_hour"]))
    row = run("INSERT INTO bookings(car_id,user_id,hours,total_price) VALUES (%s,%s,%s,%s) RETURNING *",
              (b.car_id, b.user_id, b.hours, price), "one")
    log.info("booking %s created for car %s", row["id"], b.car_id)
    return row


@app.get("/bookings/{booking_id}")
def get_booking(booking_id: int):
    row = run("SELECT * FROM bookings WHERE id=%s", (booking_id,), "one")
    if not row:
        raise HTTPException(404, "booking not found")
    return row


@app.get("/bookings")
def list_bookings(user_id: int | None = None):
    if user_id is not None:
        return run("SELECT * FROM bookings WHERE user_id=%s ORDER BY id DESC", (user_id,))
    return run("SELECT * FROM bookings ORDER BY id DESC LIMIT 100")


@app.post("/bookings/{booking_id}/finish")
def finish(booking_id: int):
    row = run("UPDATE bookings SET status='finished', finished_at=now() "
              "WHERE id=%s AND status='reserved' RETURNING *", (booking_id,), "one")
    if not row:
        raise HTTPException(409, "booking not found or already finished")
    try:
        httpx.post(f"{FLEET_URL}/cars/{row['car_id']}/release", timeout=5)
    except httpx.HTTPError as exc:
        log.error("release failed for car %s: %s", row["car_id"], exc)
    return row
