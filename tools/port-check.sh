#!/usr/bin/env bash
# Everything a porting session has to run, in one call with short output: formats the changed
# Zig, records the given fixtures, then build, test, parity and port check. Stops at the first
# failure.
#
#   tools/port-check.sh [FixtureName]...
set -uo pipefail
cd "$(dirname "$0")/.."
source tools/port-lib.sh

{ git diff --name-only --diff-filter=d HEAD; git ls-files -o --exclude-standard; } | grep '\.zig$' | sort -u |
  xargs -r zig fmt 2>&1 | grep "error" | head -20
for name in "$@"; do
  if ! out="$(../oracle/fixture.sh "$name" 2>&1)"; then
    echo "fixture $name failed:"; head -n 40 <<<"$out" | cut -c1-300; exit 1
  fi
  tail -n 1 <<<"$out"
done
first_failure | cut -c1-300 && echo "GREEN: build, test, parity, port check"
