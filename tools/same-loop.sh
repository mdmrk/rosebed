#!/usr/bin/env bash
# Loop that makes rosebed behave exactly like b1.7.3: each fresh Claude session takes the first open
# item of port/SAME.md, plays sessions in both games, fixes what differs and updates the note; then
# this script runs the four checks and commits. It never pushes.
#
#   tools/same-loop.sh [--max N] [--model M]
#
#   --max N    stop after N sessions (default 10)
#   --model M  Claude model (default: opus)
#
# Requirements: main, clean trees here and in ../oracle. Logs go to port/logs/same-*.log (gitignored).
# A failed session is kept in `git stash` (here and in ../oracle), and two failures in a row stop the loop.
set -uo pipefail
cd "$(dirname "$0")/.."
source tools/port-lib.sh

max=10 model=opus
while [[ $# -gt 0 ]]; do
  case "$1" in
    --max) max="$2"; shift ;;
    --model) model="$2"; shift ;;
    *) echo "unknown option $1" >&2; exit 2 ;;
  esac
  shift
done
[[ "$(git branch --show-current)" == main ]] || { echo "the port works on main" >&2; exit 2; }
mkdir -p port/logs

allowed=(
  "Read" "Edit" "Write" "Glob" "Grep"
  "Bash(zig build:*)" "Bash(zig fmt:*)" "Bash(zig test:*)"
  "Bash(../oracle/game.sh:*)" "Bash(../oracle/compare-game.sh:*)" "Bash(../oracle/diff-game.sh:*)"
  "Bash(../oracle/play.sh:*)" "Bash(../oracle/compare.sh:*)" "Bash(python3 ../oracle/unreached.py:*)"
  "Bash(git diff:*)" "Bash(git status:*)" "Bash(git log:*)" "Bash(git show:*)"
  "Bash(ls:*)" "Bash(cat:*)" "Bash(head:*)" "Bash(tail:*)" "Bash(sed -n:*)" "Bash(grep:*)"
  "Bash(find:*)" "Bash(wc:*)" "Bash(sort:*)" "Bash(diff:*)" "Bash(cmp:*)"
)
prompt='Read port/SAME.md and CLAUDE.md. Do the first open item of the note, one only, as the note says.
Work alone, without subagents. Do not commit, push or stash: the script that started you does it.
Before you end, update port/SAME.md: what you found, what is left, what to do next.
End your answer with two lines: `COMMIT: <conventional commit subject, in English>` and then
`SAME: DONE` (the item advanced and the checks pass), `SAME: FINISHED` (no open item is left) or
`SAME: STUCK` (say why above).'

keep() { # reason: puts the work aside
  echo "   $1; the work is in git stash"
  git stash push -qu -m "same-loop: $1"
  [[ -z "$(git -C ../oracle status --porcelain)" ]] || git -C ../oracle stash push -qu -m "same-loop: $1"
}
trap 'trap - INT TERM; echo; keep interrupted; exit 130' INT TERM

failed=0
for ((n = 1; n <= max; n++)); do
  require_clean
  log="port/logs/same-$(date +%Y%m%d-%H%M%S).log"
  echo "== $(date +%T) session $n of $max → $log"
  claude -p "$prompt" --model "$model" --permission-mode acceptEdits --strict-mcp-config \
    --add-dir ../build-artifacts ../oracle --allowedTools "${allowed[@]}" >"$log" 2>&1
  code=$?
  if ((code)); then
    keep "claude ended with $code"; tail -n 3 "$log"; exit 4
  fi
  verdict="$(grep -oE 'SAME: (DONE|FINISHED|STUCK)' "$log" | tail -1)"
  if [[ "$verdict" =~ DONE|FINISHED ]] && fixtures_kept && green; then
    subject="$(grep -oP '^`?COMMIT: \K[^`]+' "$log" | tail -1)"
    git add -A src test port tools build.zig CLAUDE.md
    git diff --cached --quiet || git commit -q -m "${subject:-fix: match the original}"
    git -C ../oracle add -A
    git -C ../oracle diff --cached --quiet || git -C ../oracle commit -q -m "${subject:-game: more sessions}"
    echo "   $(git log -1 --format='%h %s')"
    failed=0
    [[ "$verdict" == *FINISHED ]] && { echo "nothing left in port/SAME.md"; exit 0; }
  else
    keep "${verdict:-no verdict} or failed checks"; tail -n 5 "$log"
    ((++failed >= 2)) && { echo "two failures in a row; stopping"; exit 1; }
  fi
done
