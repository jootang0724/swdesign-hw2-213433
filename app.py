import os

from flask import Flask, jsonify

app = Flask(__name__)

VERSION = "0.2.0"

# LumaDesk 스터디카페 좌석 (코드 안 고정 목록)
SEATS = [
    {"id": "A-01", "floor": 1, "occupied": False},
    {"id": "A-02", "floor": 1, "occupied": True},
    {"id": "A-03", "floor": 1, "occupied": False},
    {"id": "B-01", "floor": 2, "occupied": False},
    {"id": "B-02", "floor": 2, "occupied": True},
    {"id": "B-03", "floor": 2, "occupied": False},
    {"id": "C-01", "floor": 3, "occupied": False},
    {"id": "C-02", "floor": 3, "occupied": False},
]


def seat_floor_enabled():
    """기능 깃발: 환경 변수로 좌석 층 정보 표시를 켜고 끈다."""
    return os.getenv("FEATURE_SEAT_FLOOR", "off") == "on"


@app.get("/health")
def health():
    return jsonify(status="fail", version=VERSION)


@app.get("/seats")
def seats():
    show_floor = seat_floor_enabled()
    free = [s for s in SEATS if not s["occupied"]]

    items = []
    for s in free:
        item = {"id": s["id"]}
        if show_floor:
            item["floor"] = s["floor"]
        items.append(item)

    return jsonify(
        version=VERSION,
        count=len(items),
        feature_seat_floor="on" if show_floor else "off",
        seats=items,
    )


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
