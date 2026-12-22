#!/usr/bin/env bash
# Autonomous porting loop: one fresh Claude session ports a unit from its dossier
# (tools/port-brief.sh), then this script verifies mechanically and commits. --review adds a
# second, independent session that reviews the port (costs about as much again).
#
#   tools/port-loop.sh [--verify] [--review] [--max N] [--until-layer NN] [--skip a,b] [--model M]
#
#   --verify   work on `ported` units that still lack evidence (next --verify)
#   --max N    stop after N units (default: until nothing is left)
#   --until-layer NN  stop before the first unit of a later layer (e.g. 06)
#   --skip     units to leave out (e.g. ones a parallel loop is doing)
#   --unit U   one attempt at unit U and nothing else (tools/port-local.sh --claude calls this):
#              exit 0 committed, 1 failed (reset, not marked blocked), 4 usage limit, 5 no answer
#   --note F   file whose text is added to the prompt
#   --review   run /port-review in a second session before committing
#   --model M  Claude model (default: sonnet)
#
# Requirements: run on main (the project works directly on main), clean tree. Phase 0 of
# port/PLAN.md should be complete. Logs go to port/logs/ (gitignored). Fixture generators the
# sessions write in ../oracle are committed there (private repo) with the unit.
# Parallel loops: one git worktree per loop, with disjoint --skip lists; rebase onto main serially.
set -uo pipefail
cd "$(dirname "$0")/.."

verify=""; review=""; max=100000; until=""; skip=""; only=""; note=""; model=(--model sonnet)
while [[ $# -gt 0 ]]; do
  case "$1" in
    --verify) verify="--verify" ;;
    --review) review=1 ;;
    --max) max="$2"; shift ;;
    --until-layer) until="$2"; shift ;;
    --skip) skip="$2"; shift ;;
    --model) model=(--model "$2"); shift ;;
    --unit) only="$2"; shift ;;
    --note) note="$(cat "$2")" || exit 2; shift ;;
    *) echo "unknown option $1" >&2; exit 2 ;;
  esac
  shift
done

branch="$(git branch --show-current)"
[[ "$branch" == "main" ]] || { echo "the port works on main; current branch is $branch" >&2; exit 2; }
mkdir -p port/logs
source tools/port-lib.sh

allowed=(
  "Read" "Edit" "Write" "Glob" "Grep"
  "Bash(zig build:*)" "Bash(zig fmt:*)" "Bash(zig test:*)"
  "Bash(../oracle/fixture.sh:*)" "Bash(../oracle/manifest.sh:*)" "Bash(tools/port-brief.sh:*)" "Bash(tools/port-check.sh:*)"
  "Bash(git diff:*)" "Bash(git status:*)" "Bash(git log:*)" "Bash(git show:*)"
  "Bash(ls:*)" "Bash(cat:*)" "Bash(head:*)" "Bash(tail:*)" "Bash(sed -n:*)" "Bash(grep:*)"
  "Bash(rg:*)" "Bash(find:*)" "Bash(wc:*)" "Bash(awk:*)" "Bash(sort:*)" "Bash(diff:*)"
)

# Every step of a session re-reads its whole context, so the session starts bare: no MCP
# servers, plugins or skills, four tools, and the instructions and dossier already in the prompt.
# What is the same for every unit goes in the system prompt, which stays cached between sessions.
# Token use per session goes to port/logs/usage.tsv.
run_claude() { # skill unit logfile [note]
  local out common; out="$(mktemp)"
  common="$(awk 'f >= 2; /^---$/ { f++ }' ".claude/skills/$1/SKILL.md"; echo; tools/port-brief.sh "$2" --session-common)"
  {
    echo "The unit is \`$2\`. ${4:-}"
    echo "Its dossier follows (also at port/logs/$2.brief.md; do not read it again)."; echo
    cat "port/logs/$2.brief.md"
  } | claude -p "${model[@]}" --append-system-prompt "$common" --permission-mode acceptEdits --output-format json \
    --strict-mcp-config --disable-slash-commands --setting-sources project,local \
    --tools "Read,Edit,Write,Bash" --add-dir ../build-artifacts ../oracle \
    --allowedTools "${allowed[@]}" >"$out" 2>>"$3"
  jq -e '.is_error and .usage.output_tokens == 0' "$out" >/dev/null 2>&1 && ran=""
  if jq -e .result "$out" >/dev/null 2>&1; then
    jq -r .result "$out" >>"$3"
    [[ -s port/logs/usage.tsv ]] || printf 'date\tunit\tskill\tmodel\tturns\tnew\tcache_read\toutput\tseconds\n' >port/logs/usage.tsv
    jq -r --arg d "$(date +%FT%T)" --arg u "$2" --arg s "$1" --arg m "${model[1]}" \
      '[$d, $u, $s, $m, .num_turns, (.usage.input_tokens + .usage.cache_creation_input_tokens), .usage.cache_read_input_tokens, .usage.output_tokens, (.duration_ms / 1000 | floor)] | @tsv' \
      "$out" | tee -a port/logs/usage.tsv | awk -F'\t' '{ printf "   %s: %d turns, %dK new, %dK re-read, %dK written, %d s\n", $3, $5, $6/1000, $7/1000, $8/1000, $9 }'
  else
    cat "$out" >>"$3"
    ran=""
  fi
  rm -f "$out"
}

# Ctrl+C reaches Claude too, which ends as if nothing happened: without this the unit would count as
# failed and, the second time, stay blocked.
start=""
interrupted() {
  trap - INT TERM
  echo; echo "   interrupted; resetting this unit and stopping (nothing marked)"
  [[ -n "$start" ]] && reset_to "$start"
  exit 130
}

declare -A tries=()
for ((n = 0; n < max; n++)); do
  require_clean
  if [[ -n "$only" ]]; then unit="$only"
  else unit="$(zig build port -- next $verify ${skip:+--skip "$skip"} 2>/dev/null)" || { echo "no units left"; break; }
  fi
  if [[ -n "$until" ]] && (( 10#$(layer_of "$unit") > 10#$until )); then
    echo "next unit $unit is past layer $until; stopping"; break
  fi
  start="$(git rev-parse HEAD)"; ran=1
  trap interrupted INT TERM
  log="port/logs/$unit.log"
  : >"$log"
  tools/port-brief.sh "$unit" --session >"port/logs/$unit.brief.md"
  tries[$unit]=$(( ${tries[$unit]:-0} + 1 ))
  echo "== $(date +%T) unit $unit (attempt ${tries[$unit]}) → $log"

  if [[ -n "$verify" ]]; then
    run_claude port-unit "$unit" "$log" "This is a verification pass: the unit is already ported. Add fixtures and evidence, fix any divergence you find, and upgrade statuses to verified where proven."
  else
    run_claude port-unit "$unit" "$log" "$note"
  fi
  if grep -qiE "hit your .*limit|usage limit|rate limit|credit balance" "$log"; then
    echo "   usage limit reached; resetting this unit and stopping (nothing marked)"
    reset_to "$start"; exit 4
  fi
  if [[ -z "$ran" ]]; then # no answer at all (killed, no network, bad login): not the unit's fault
    echo "   the session did not finish, see $log; resetting this unit and stopping (nothing marked)"
    reset_to "$start"; exit 5
  fi
  [[ -n "$review" ]] && run_claude port-review "$unit" "$log"
  if grep -qiE "hit your .*limit|usage limit|rate limit|credit balance" "$log"; then
    echo "   usage limit reached during review; resetting this unit and stopping (nothing marked)"
    reset_to "$start"; exit 4
  fi

  verdict="UNIT: DONE"; [[ -n "$review" ]] && verdict="REVIEW: PASS"
  if tail -n 40 "$log" | grep -q "$verdict" && fixtures_kept && green; then
    commit_unit "$unit" "${verify:+verify }$(zig build port -- show "$unit" 2>/dev/null | head -1)" ${only:+-m "Ported-by: ${model[1]}"}
    [[ -n "$only" ]] && exit 0
  else
    echo "   failed (review or checks); resetting"
    reset_to "$start"
    [[ -n "$only" ]] && exit 1
    if (( ${tries[$unit]} >= 2 )); then
      zig build port -- mark "$unit" blocked "port-loop: failed twice, see port/logs/$unit.log" >/dev/null 2>&1
      zig build port -- report >/dev/null 2>&1
      git add -A port && git commit -q -m "port($unit): blocked after two failed attempts"
      skip="${skip:+$skip,}$unit"
    fi
  fi
done
