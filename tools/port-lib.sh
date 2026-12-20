# Shared by tools/port-loop.sh and tools/port-local.sh. Sourced from the repo root.

green() {
  zig build >/dev/null 2>&1 && zig build test >/dev/null 2>&1 \
    && zig build parity >/dev/null 2>&1 && zig build port -- check >/dev/null 2>&1
}

first_failure() { # prints the first errors of the first failing check
  local step
  for step in "build" "build test" "build parity" "build port -- check"; do
    if ! out="$(zig $step 2>&1)"; then
      echo "\`zig $step\` failed:"
      grep -vE "^\s*\+-|^Build Summary|^failed command|transitive failure" <<<"$out" | head -n 60
      return 1
    fi
  done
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
