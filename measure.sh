#!/bin/bash
# 배포 중 실패 응답 수 측정
#   사용법: bash measure.sh bluegreen {blue|green}
#           bash measure.sh recreate  {v0.1.0|v0.2.0}
# 0.1초 간격(1초보다 짧음)으로 계속 요청을 보내면서 배포를 수행하고
# HTTP 응답 코드를 모아 실패 수를 센다. 000 은 연결 실패다.
set -u

MODE="${1:-}"
ARG="${2:-}"
DIR="$(cd "$(dirname "$0")" && pwd)"
IMG=ghcr.io/jootang0724/swdesign-hw2-213433
N=100
INTERVAL=0.1
OUT=$(mktemp)

case "$MODE" in
  bluegreen) URL="http://localhost:8080/health" ;;
  recreate)  URL="http://localhost:8090/health" ;;
  *) echo "사용법: bash measure.sh {bluegreen|recreate} <대상>"; exit 2 ;;
esac

echo "측정 대상: $URL   요청 $N회 / 간격 ${INTERVAL}초"

# 요청 루프를 백그라운드로 시작
(
  for _ in $(seq 1 $N); do
    curl -s -o /dev/null -w "%{http_code}\n" --max-time 2 "$URL" >> "$OUT"
    sleep $INTERVAL
  done
) &
LOOP=$!

sleep 2   # 정상 응답을 먼저 쌓은 뒤 배포 수행

echo "--- 배포 시작 ---"
if [ "$MODE" = "bluegreen" ]; then
  bash "$DIR/switch.sh" "$ARG"
else
  docker rm -f solo > /dev/null 2>&1
  docker run -d --name solo -p 8090:5000 "$IMG:$ARG" > /dev/null
fi
echo "--- 배포 끝 ---"

wait $LOOP

TOTAL=$(wc -l < "$OUT")
OK=$(grep -c '^200$' "$OUT" || true)
FAIL=$((TOTAL - OK))

echo
echo "===== 결과 ($MODE) ====="
echo "전체 요청 : $TOTAL"
echo "성공(200) : $OK"
echo "실패      : $FAIL"
echo "--- 응답 코드별 ---"
sort "$OUT" | uniq -c | awk '{printf "  %s : %s회\n", $2, $1}'
echo "--- 응답 코드 순서 ---"
tr '\n' ' ' < "$OUT"; echo
rm -f "$OUT"
