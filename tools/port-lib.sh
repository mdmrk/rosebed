# Shared by tools/port-loop.sh and tools/port-local.sh. Sourced from the repo root.

guard=() # command prefix for the checks, and extra `zig build` flags; port-local.sh sets both
jobs=()
trace() { :; }

green() {
  local step
  for step in "" "test" "parity" "port -- check"; do
    trace "green: zig build $step"
    "${guard[@]}" zig build "${jobs[@]}" $step >/dev/null 2>&1 || return 1
  done
}

first_failure() { # prints the first errors of the first failing check
  local step out code
  for step in "" "test" "parity" "port -- check"; do
    trace "check: zig build $step"
    out="$("${guard[@]}" zig build "${jobs[@]}" $step 2>&1)"; code=$?
    if ((code)); then
      echo "\`zig build $step\` failed (exit $code; 124 is a timeout, 137 out of memory):"
      grep -vE "^\s*\+-|^Build Summary|^failed command|transitive failure" <<<"$out" |
        awk '/^ *\/usr\/lib\/zig\// { skip = 2; next } skip > 0 { skip--; next } { print }' | head -n 60
      return 1
    fi
  done
}

quick_failure() { # unit: the unit tests and the unit's own parity tests, in one call; prints the errors
  local filter out code
  filter="$(awk -F'\t' -v u="$1" '$2 == u { print $4 }' port/units.tsv),BlockBehaviour,WorldGenBehaviour,TerrainBehaviour"
  trace "quick check: $filter"
  out="$("${guard[@]}" zig build "${jobs[@]}" test parity -Dparity-filter="$filter" 2>&1)"; code=$?
  if ((code)); then
    echo "\`zig build test parity\` failed (exit $code; 124 is a timeout, 137 out of memory):"
    grep -vE "^\s*\+-|^Build Summary|^failed command|transitive failure" <<<"$out" |
      awk '/^ *\/usr\/lib\/zig\// { skip = 2; next } skip > 0 { skip--; next } { print }' | head -n 60
    return 1
  fi
}

fixtures_kept() { # recorded fixtures may gain records, never lose or change one
  local lost
  lost="$(git diff --numstat HEAD -- test/parity/fixtures | awk -F'\t' '$2 != 0 { print $3 }')"
  [[ -z "$lost" ]] || { echo "   recorded fixtures were changed: $lost"; return 1; }
}

reset_to() { # commit
  git reset --hard "$1" >/dev/null
  git clean -fdq -- src test port/status.tsv tools
  git -C ../oracle checkout -q -- . && git -C ../oracle clean -fdq -- src
}

layer_of() { # unit
  awk -F'\t' -v u="$1" '$2 == u { split($1, l, "-"); print l[1]; exit }' port/units.tsv
}

require_clean() {
  if ! git diff --quiet || ! git diff --cached --quiet; then
    echo "working tree is dirty; commit or stash first" >&2; exit 1
  fi
  if [[ -n "$(git -C ../oracle status --porcelain)" ]]; then
    echo "../oracle has uncommitted changes; commit them first" >&2; exit 1
  fi
}

commit_unit() { # unit message-suffix trailer...
  local unit="$1" suffix="$2"; shift 2
  zig build port -- report >/dev/null 2>&1
  git add -A src test port tools build.zig .claude
  git commit -q -m "port($unit): $suffix" -m "Ported: $unit" "$@"
  echo "   committed $(git rev-parse --short HEAD)"
  if [[ -n "$(git -C ../oracle status --porcelain)" ]]; then
    git -C ../oracle add -A && git -C ../oracle commit -q -m "fixtures: $unit"
  fi
}
