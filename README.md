# swdesign-hw2-213433

SW설계 과제 2 — 좌석 예약 서비스의 릴리스 자동화와 무중단 배포

LumaDesk 좌석 예약 서비스의 배포 과정을 GitHub Actions, GitHub Packages(ghcr.io),
nginx 리버스 프록시로 자동화한다. 본 과제의 대상 범위는 좌석 **조회** API이며,
좌석 자료는 코드 안의 고정 목록이다.

## 서비스

| 경로 | 응답 |
|---|---|
| `GET /health` | `{"status":"ok","version":"0.2.0"}` |
| `GET /seats` | 빈 좌석 목록 (사용 중인 좌석 제외) |

`FEATURE_SEAT_FLOOR=on` 이면 `/seats` 응답의 각 좌석에 `floor`(층)가 추가된다.
기본값은 `off` 이다.

## 구성

```
사용자 → localhost:8080 (nginx proxy)
               │  proxy_pass http://{blue|green}:5000
        ┌──────┴──────┐
   blue (8081)    green (8082)
     v0.1.0          v0.2.0
      ── docker network: lumanet ──
```

## 파일

| 파일 | 역할 |
|---|---|
| `app.py` | 좌석 예약 API (Flask) |
| `test_app.py` | 테스트 6개 — health 2, seats 2, 기능 깃발 2 |
| `Dockerfile` | `python:3.12-slim` 기반 이미지 정의 |
| `.github/workflows/release.yml` | 태그 기반 릴리스 워크플로 (test → release) |
| `deploy/default.conf` | nginx 리버스 프록시 설정 |
| `switch.sh` | 블루그린 전환 (health 확인 후에만 전환) |
| `measure.sh` | 배포 중 실패 응답 수 측정 |

---

# 실행 순서

## 1. 릴리스

`v` 로 시작하는 태그를 push 하면 `release` 워크플로가 실행된다.
`test` 잡이 통과해야만 `release` 잡이 실행되어 이미지가 ghcr.io 에 올라간다
(`needs: test`).

```bash
# 로컬 테스트 먼저
python3 -m venv .venv
source .venv/bin/activate
pip install -q -r requirements.txt
pytest -q

# 릴리스
git add .
git commit -m "..."
git push
git tag v0.1.0
git push origin v0.1.0

# 확인
gh run list
gh api user/packages/container/swdesign-hw2-213433/versions \
  --jq '.[] | select(.metadata.container.tags|length>0) | .metadata.container.tags[]'
```

테스트가 실패하면 `release` 잡이 실행되지 않으므로 이미지가 만들어지지 않는다.

## 2. 컨테이너 실행

```bash
IMG=ghcr.io/jootang0724/swdesign-hw2-213433

docker pull $IMG:v0.1.0
docker pull $IMG:v0.2.0
docker network create lumanet

# 블루(구버전)와 그린(신버전)을 서로 다른 포트로 함께 띄운다
docker run -d --name blue  --network lumanet -p 8081:5000 $IMG:v0.1.0
docker run -d --name green --network lumanet -p 8082:5000 $IMG:v0.2.0

# 프록시 하나가 둘 중 하나로 요청을 넘긴다
docker run -d --name proxy --network lumanet -p 8080:80 \
  -v "$PWD/deploy:/etc/nginx/conf.d:ro" nginx:alpine

curl -s localhost:8080/health
```

기능 깃발을 켜려면 실행할 때 환경 변수만 준다 (이미지 재빌드 없음).

```bash
docker rm -f green
docker run -d --name green --network lumanet -p 8082:5000 \
  -e FEATURE_SEAT_FLOOR=on $IMG:v0.2.0
```

## 3. 전환

```bash
bash switch.sh green
```

대상의 `/health` 를 먼저 확인하고, `"status":"ok"` 일 때만 nginx 설정을 바꿔
`nginx -s reload` 로 전환한다. 확인에 실패하면 설정을 바꾸지 않고 현재 대상을 유지한다.

무중단 여부 측정:

```bash
bash measure.sh bluegreen blue     # 블루그린 전환 중 실패 응답 수
bash measure.sh recreate  v0.2.0   # 같은 포트에서 멈췄다 새로 띄우기 (비교군)
```

## 4. 되돌리기

```bash
time bash switch.sh blue
curl -s localhost:8080/health
```

이전 판의 컨테이너가 계속 떠 있으므로 전달 대상만 되돌리면 된다.

## 정리

```bash
docker rm -f proxy blue green solo
docker network rm lumanet
```
