import pytest
from fastapi.testclient import TestClient

from app.main import app, fine_amount

client = TestClient(app)


def test_health():
    assert client.get("/health").json() == {"status": "ok"}


def test_fine_amount():
    assert fine_amount("parking") == 10000


def test_unknown_kind():
    with pytest.raises(ValueError):
        fine_amount("teleport")
    assert client.post("/fines", json={"booking_id": 1, "kind": "teleport"}).status_code == 422
