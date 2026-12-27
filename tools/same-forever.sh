#!/usr/bin/env bash
# tools/same-forever.sh [options of same-loop.sh]    same-loop.sh, waiting out Claude's usage limits
set -uo pipefail
cd "$(dirname "$0")/.." || exit 2
loop=tools/same-loop.sh; out=docs/port/logs/same-forever.log; noanswer=0; main=$$
mkdir -p docs/port/logs
say() { echo "== $(date '+%F %T') $*" | tee -ia "$out"; }
reset_epoch() {
  local now t e; now=$(date +%s)
  t="$(grep -aoiE 'limit.*resets [^(]*' <<<"$1" | tail -1 | sed -E 's/.*resets (at )?//I; s/,/ /g; s/ at / /')"
  if [[ -n "${t// }" ]] && e="$(date -d "$t" +%s 2>/dev/null)"; then
    if (( e <= now - 600 )); then e="$(date -d "tomorrow $t" +%s 2>/dev/null || echo $((now + 1800)))"
    elif (( e <= now )); then e=$((now + 180)); fi
    echo $((e + 120))
  else echo $((now + 1800)); fi
}
[[ "${1:-}" == --test ]] && { date -d "@$(reset_epoch "$2")" '+%F %T'; exit; }
( while sleep 60 && kill -0 $main 2>/dev/null; do
    l=$(pgrep -P $main -f "$loop") || continue
    for p in $(pgrep -P "$l" -f 'claude -p'); do
      (( $(ps -o etimes= -p "$p" || echo 0) > 14400 )) && kill -TERM "$p"
    done
  done ) >/dev/null 2>&1 &
while :; do
  (( $(df --output=avail -BG . | tail -1 | tr -dc 0-9) < 40 )) && { say "less than 40 GB free; stopping"; exit 3; }
  before=$(git rev-parse HEAD)
  "$loop" "$@" 2>&1 | tee -ia "$out"; code=${PIPESTATUS[0]}
  [[ $(git rev-parse HEAD) != "$before" ]] && noanswer=0
  ((code == 4)) || { say "same-loop ended with code $code"; exit "$code"; }
  log="$(grep -aoP '→ \K\S+' "$out" | tail -1)"; msg="$(tail -n 5 "$log")"
  if grep -qiE 'hit your .*limit|usage limit|rate limit' <<<"$msg"; then
    noanswer=0; until=$(reset_epoch "$msg")
  else
    (( ++noanswer > 12 )) && { say "no answer 13 times; stopping"; exit 5; }
    until=$(( $(date +%s) + 1200 ))
  fi
  say "code $code; resuming at $(date -d "@$until" '+%F %T')"
  while (( $(date +%s) < until )); do sleep 30; done
done
