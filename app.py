from flask import Flask, jsonify

app = Flask(__name__)

VERSION = "0.1.0"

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


@app.get("/health")
def health():
    return jsonify(status="ok", version=VERSION)


@app.get("/seats")
def seats():
    free = [s for s in SEATS if not s["occupied"]]
    return jsonify(
        version=VERSION,
        count=len(free),
        seats=[{"id": s["id"]} for s in free],
    )


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
