#!/usr/bin/env bash
# tools/same-loop.sh [--max N] [--model M]    see "The loop" in docs/port/SAME.md
set -uo pipefail
cd "$(dirname "$0")/.."

green() {
  local step
  for step in "" "test" "parity" "port -- check"; do
    zig build $step >/dev/null 2>&1 || return 1
  done
}
fixtures_kept() {
  local lost
  lost="$(git diff --numstat HEAD -- test/parity/fixtures | awk -F'\t' '$2 != 0 { print $3 }')"
  [[ -z "$lost" ]] || { echo "   recorded fixtures were changed: $lost"; return 1; }
}
require_clean() {
  if [[ -n "$(git status --porcelain)$(git -C ../oracle status --porcelain)" ]]; then
    echo "uncommitted changes in rosebed or ../oracle; commit or stash them first" >&2; exit 1
  fi
}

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
mkdir -p docs/port/logs

allowed=(
  "Read" "Edit" "Write" "Glob" "Grep"
  "Bash(zig build:*)" "Bash(zig fmt:*)" "Bash(zig test:*)"
  "Bash(../oracle/game.sh:*)" "Bash(../oracle/compare-game.sh:*)" "Bash(../oracle/diff-game.sh:*)"
  "Bash(../oracle/play.sh:*)" "Bash(../oracle/compare.sh:*)"
  "Bash(../oracle/cover.py:*)" "Bash(../oracle/cover-fixtures.sh:*)" "Bash(../oracle/fixture.sh:*)"
  "Bash(git diff:*)" "Bash(git status:*)" "Bash(git log:*)" "Bash(git show:*)" "Bash(git -C ../oracle diff:*)"
  "Bash(ls:*)" "Bash(cat:*)" "Bash(head:*)" "Bash(tail:*)" "Bash(sed -n:*)" "Bash(grep:*)"
  "Bash(find:*)" "Bash(wc:*)" "Bash(sort:*)" "Bash(diff:*)" "Bash(cmp:*)"
)
prompt='Read docs/port/SAME.md and CLAUDE.md. Do the first open item of the note, one only, as the note says.
Work alone, without subagents. Do not commit, push or stash: the script that started you does it.
Before you end, update docs/port/SAME.md: what you found, what is left, what to do next.
End your answer with two lines: `COMMIT: <conventional commit subject, in English>` and then
`SAME: DONE` (the item advanced and the checks pass), `SAME: FINISHED` (no open item is left) or
`SAME: STUCK` (say why above).'

review='The uncommitted lines of ../oracle/cover-except.tsv (git -C ../oracle diff, or the whole file if it is new)
claim that an outcome of the original game cannot be reached. Doubt each one: read the Java and its callers in
../build-artifacts. Hard to reach, rare, or not worth it is no reason; only impossible is, or something that hangs
on the machine (a disk or driver error). Delete the lines that do not hold. Change nothing else. End with `REVIEW: DONE`.'

keep() {
  echo "   $1; the work is in git stash"
  git stash push -qu -m "same-loop: $1"
  [[ -z "$(git -C ../oracle status --porcelain)" ]] || git -C ../oracle stash push -qu -m "same-loop: $1"
}
trap 'trap - INT TERM; echo; keep interrupted; exit 130' INT TERM

failed=0
for ((n = 1; n <= max; n++)); do
  require_clean
  log="docs/port/logs/same-$(date +%Y%m%d-%H%M%S).log"
  echo "== $(date +%T) session $n of $max → $log"
  claude -p "$prompt" --model "$model" --permission-mode acceptEdits --strict-mcp-config \
    --add-dir ../build-artifacts ../oracle --allowedTools "${allowed[@]}" >"$log" 2>&1
  code=$?
  if ((code)); then
    keep "claude ended with $code"; tail -n 3 "$log"; exit 4
  fi
  if [[ -n "$(git -C ../oracle status --porcelain -- cover-except.tsv)" ]]; then
    echo "   reviewing the new excuses"
    claude -p "$review" --model "$model" --permission-mode acceptEdits --strict-mcp-config \
      --add-dir ../build-artifacts ../oracle --allowedTools "${allowed[@]}" >"$log.review" 2>&1 ||
      { cat "$log.review" >>"$log"; keep "the review ended early"; tail -n 3 "$log"; exit 4; }
    grep -q 'REVIEW: DONE' "$log.review" || git -C ../oracle checkout -q -- cover-except.tsv 2>/dev/null
  fi
  verdict="$(grep -oE 'SAME: (DONE|FINISHED|STUCK)' "$log" | tail -1)"
  if [[ "$verdict" =~ DONE|FINISHED ]] && fixtures_kept && green; then
    subject="$(grep -oP '^`?COMMIT: \K[^`]+' "$log" | tail -1)"
    git add -A src test port tools build.zig build.zig.zon CLAUDE.md
    git diff --cached --quiet || git commit -q -m "${subject:-fix: match the original}"
    git -C ../oracle add -A
    git -C ../oracle diff --cached --quiet || git -C ../oracle commit -q -m "${subject:-game: more sessions}"
    echo "   $(git log -1 --format='%h %s')"
    failed=0
    if [[ "$verdict" == *FINISHED ]]; then
      if ../oracle/cover-all.sh; then echo "nothing left: all the same, no gaps"; exit 0; fi
      echo "   the note says finished, but the coverage does not; going on"
    fi
    ../oracle/cover.py | grep -E '^(whole|only|GAPS)'
  else
    keep "${verdict:-no verdict} or failed checks"; tail -n 5 "$log"
    ((++failed >= 2)) && { echo "two failures in a row; stopping"; exit 1; }
  fi
done
