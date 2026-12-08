from fastapi.testclient import TestClient

from app.main import app, calc_price

client = TestClient(app)


def test_health():
    assert client.get("/health").json() == {"status": "ok"}


def test_price_no_discount():
    assert calc_price(5, 1000) == 5000


def test_price_discount_24h():
    assert calc_price(24, 1000) == 21600


def test_hours_validation():
    assert client.post("/bookings", json={"car_id": 1, "user_id": 1, "hours": 0}).status_code == 422
