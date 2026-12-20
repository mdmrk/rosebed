#!/usr/bin/env bash
# Autonomous porting loop: one fresh Claude session ports a unit, a second fresh
# session reviews it, then this script verifies mechanically and commits.
#
#   tools/port-loop.sh [--verify] [--max N] [--until-layer NN] [--skip a,b] [--model M]
#
#   --verify   work on `ported` units that still lack evidence (next --verify)
#   --max N    stop after N units (default: until nothing is left)
#   --until-layer NN  stop before the first unit of a later layer (e.g. 06)
#   --skip     units to leave out (e.g. ones a parallel loop is doing)
#
# Requirements: run on main (the project works directly on main), clean tree. Phase 0 of
# port/PLAN.md should be complete. Logs go to port/logs/ (gitignored). Fixture generators the
# sessions write in ../oracle are committed there (private repo) with the unit.
# Parallel loops: one git worktree per loop, with disjoint --skip lists; rebase onto main serially.
set -uo pipefail
cd "$(dirname "$0")/.."

verify=""; max=100000; until=""; skip=""; model=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --verify) verify="--verify" ;;
    --max) max="$2"; shift ;;
    --until-layer) until="$2"; shift ;;
    --skip) skip="$2"; shift ;;
    --model) model=(--model "$2"); shift ;;
    *) echo "unknown option $1" >&2; exit 2 ;;
  esac
  shift
done

branch="$(git branch --show-current)"
[[ "$branch" == "main" ]] || { echo "the port works on main; current branch is $branch" >&2; exit 2; }
mkdir -p port/logs

allowed=(
  "Read" "Edit" "Write" "Glob" "Grep"
  "Bash(zig build:*)" "Bash(zig fmt:*)" "Bash(zig test:*)"
  "Bash(../oracle/fixture.sh:*)" "Bash(../oracle/manifest.sh:*)"
  "Bash(git diff:*)" "Bash(git status:*)" "Bash(git log:*)" "Bash(git show:*)"
  "Bash(ls:*)" "Bash(cat:*)" "Bash(head:*)" "Bash(tail:*)" "Bash(sed -n:*)" "Bash(grep:*)"
  "Bash(rg:*)" "Bash(find:*)" "Bash(wc:*)" "Bash(awk:*)" "Bash(sort:*)" "Bash(diff:*)"
)

run_claude() { # prompt logfile
  claude -p "$1" "${model[@]}" --permission-mode acceptEdits \
    --add-dir ../build-artifacts ../oracle \
    --allowedTools "${allowed[@]}" >>"$2" 2>&1
}

green() {
  zig build >/dev/null 2>&1 && zig build test >/dev/null 2>&1 \
    && zig build parity >/dev/null 2>&1 && zig build port -- check >/dev/null 2>&1
}

reset_to() { # commit
  git reset --hard "$1" >/dev/null
  git clean -fdq -- src test port tools
  git -C ../oracle checkout -q -- . && git -C ../oracle clean -fdq -- src
}

layer_of() { # unit
  awk -F'\t' -v u="$1" '$2 == u { split($1, l, "-"); print l[1]; exit }' port/units.tsv
}

declare -A tries=()
for ((n = 0; n < max; n++)); do
  if ! git diff --quiet || ! git diff --cached --quiet; then
    echo "working tree is dirty; commit or stash first" >&2; exit 1
  fi
  if [[ -n "$(git -C ../oracle status --porcelain)" ]]; then
    echo "../oracle has uncommitted changes; commit them first" >&2; exit 1
  fi
  unit="$(zig build port -- next $verify ${skip:+--skip "$skip"} 2>/dev/null)" || { echo "no units left"; break; }
  if [[ -n "$until" ]] && (( 10#$(layer_of "$unit") > 10#$until )); then
    echo "next unit $unit is past layer $until; stopping"; break
  fi
  start="$(git rev-parse HEAD)"
  log="port/logs/$unit.log"
  : >"$log"
  tries[$unit]=$(( ${tries[$unit]:-0} + 1 ))
  echo "== $(date +%T) unit $unit (attempt ${tries[$unit]}) → $log"

  if [[ -n "$verify" ]]; then
    run_claude "/port-unit $unit (verification pass: the unit is already ported; add fixtures/evidence, fix any divergence found, and upgrade statuses to verified where proven)" "$log"
  else
    run_claude "/port-unit $unit" "$log"
  fi
  if grep -qiE "hit your .*limit|usage limit|rate limit|credit balance" "$log"; then
    echo "   usage limit reached; resetting this unit and stopping (nothing marked)"
    reset_to "$start"; exit 4
  fi
  run_claude "/port-review $unit" "$log"
  if grep -qiE "hit your .*limit|usage limit|rate limit|credit balance" "$log"; then
    echo "   usage limit reached during review; resetting this unit and stopping (nothing marked)"
    reset_to "$start"; exit 4
  fi

  if tail -n 40 "$log" | grep -q "REVIEW: PASS" && green; then
    zig build port -- report >/dev/null 2>&1
    git add -A src test port tools build.zig .claude
    git commit -q -m "port($unit): ${verify:+verify }$(zig build port -- show "$unit" 2>/dev/null | head -1)" \
      -m "Ported: $unit"
    echo "   committed $(git rev-parse --short HEAD)"
    if [[ -n "$(git -C ../oracle status --porcelain)" ]]; then
      git -C ../oracle add -A && git -C ../oracle commit -q -m "fixtures: $unit"
    fi
  else
    echo "   failed (review or checks); resetting"
    reset_to "$start"
    if (( ${tries[$unit]} >= 2 )); then
      zig build port -- mark "$unit" blocked "port-loop: failed twice, see port/logs/$unit.log" >/dev/null 2>&1
      zig build port -- report >/dev/null 2>&1
      git add -A port && git commit -q -m "port($unit): blocked after two failed attempts"
      skip="${skip:+$skip,}$unit"
    fi
  fi
done
