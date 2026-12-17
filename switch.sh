#!/bin/bash
# 블루그린 전환 스크립트
#   사용법: bash switch.sh {blue|green}
#   1) 전환 대상의 /health 를 확인하고
#   2) 정상일 때만 nginx 설정을 바꿔 전환한 뒤
#   3) 프록시 응답이 실제로 대상 버전으로 바뀔 때까지 확인한다.
set -u

TARGET="${1:-}"
DIR="$(cd "$(dirname "$0")" && pwd)"
CONF="$DIR/deploy/default.conf"
PROXY_URL="http://localhost:8080/health"

if [ "$TARGET" != "blue" ] && [ "$TARGET" != "green" ]; then
  echo "사용법: bash switch.sh {blue|green}"
  exit 2
fi

START=$(date +%s.%N)
CURRENT=$(grep -oP 'proxy_pass http://\K[a-z]+' "$CONF")
echo "현재 대상: $CURRENT  ->  전환 요청: $TARGET"

# 1) 전환 전 대상 상태 확인
echo -n "[1] health 확인: "
BODY=$(docker exec proxy wget -qO- -T 2 "http://$TARGET:5000/health" 2>/dev/null || true)
if ! echo "$BODY" | grep -q '"status":"ok"'; then
  echo "실패 -> 전환하지 않고 현재 대상($CURRENT) 유지"
  echo "    응답: ${BODY:-<없음>}"
  exit 1
fi
echo "정상 $BODY"

WANT=$(echo "$BODY" | grep -oP '"version":"\K[^"]+')

# 2) 정상일 때만 nginx 설정 변경 후 재적용
sed -i "s#proxy_pass http://[a-z]*:5000#proxy_pass http://$TARGET:5000#" "$CONF"
docker exec proxy nginx -s reload > /dev/null 2>&1
echo "[2] nginx 설정 변경 및 reload"

# 3) 프록시 응답이 실제로 바뀔 때까지 확인 (reload 는 비동기)
echo -n "[3] 전환 확인: "
for _ in $(seq 1 50); do
  GOT=$(curl -s --max-time 2 "$PROXY_URL" | grep -oP '"version":"\K[^"]+' || true)
  [ "$GOT" = "$WANT" ] && break
  sleep 0.1
done
END=$(date +%s.%N)

if [ "${GOT:-}" = "$WANT" ]; then
  printf '프록시 응답 version=%s  (소요 %.2f초)\n' "$GOT" "$(echo "$END - $START" | bc)"
  echo "전환 완료: $CURRENT -> $TARGET"
else
  echo "확인 실패 (프록시 응답 version=${GOT:-<없음>}, 기대 $WANT)"
  exit 1
fi
