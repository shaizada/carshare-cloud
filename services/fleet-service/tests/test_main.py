from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_health():
    assert client.get("/health").json() == {"status": "ok"}


def test_status_validation():
    assert client.patch("/cars/1/status", json={"status": "broken"}).status_code == 422


def test_upload_phase_validation():
    r = client.post("/cars/1/inspection-upload-url", json={"booking_id": 1, "phase": "during"})
    assert r.status_code == 422
