import os

from app import app, SEATS

client = app.test_client()


def test_health_status_ok():
    body = client.get("/health").get_json()
    assert body["status"] == "ok"


def test_health_has_version():
    body = client.get("/health").get_json()
    assert body["version"].count(".") == 2


def test_seats_not_empty():
    body = client.get("/seats").get_json()
    assert body["count"] > 0
    assert len(body["seats"]) == body["count"]


def test_seats_exclude_occupied():
    occupied = {s["id"] for s in SEATS if s["occupied"]}
    returned = {s["id"] for s in client.get("/seats").get_json()["seats"]}
    assert occupied & returned == set()


def test_seat_floor_flag_off(monkeypatch):
    monkeypatch.delenv("FEATURE_SEAT_FLOOR", raising=False)
    body = client.get("/seats").get_json()
    assert body["feature_seat_floor"] == "off"
    assert all("floor" not in s for s in body["seats"])


def test_seat_floor_flag_on(monkeypatch):
    monkeypatch.setenv("FEATURE_SEAT_FLOOR", "on")
    body = client.get("/seats").get_json()
    assert body["feature_seat_floor"] == "on"
    assert all("floor" in s for s in body["seats"])
