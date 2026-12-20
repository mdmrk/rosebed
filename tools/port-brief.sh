#!/usr/bin/env bash
# Prints the dossier for one unit: everything a porting session needs, so it does not have to
# explore. It contains decompiled Java, so write it under port/logs/ (gitignored), never commit it.
#
#   tools/port-brief.sh <unit> [--examples]
#
#   --examples  inline a complete worked example (port, fixture generator, parity test)
set -uo pipefail
cd "$(dirname "$0")/.."

unit="${1:?unit}"; examples="${2:-}"
artifacts=../build-artifacts
line="$(awk -F'\t' -v u="$unit" '$2 == u' port/units.tsv)"
[[ -n "$line" ]] || { echo "unknown unit $unit" >&2; exit 2; }
layer="$(cut -f1 <<<"$line")"
IFS=, read -ra classes <<<"$(cut -f4 <<<"$line")"

class_row() { awk -F'\t' -v c="$1" '$1 == c' port/classes.tsv; }
unit_of() { awk -F'\t' -v c="$1" 'NR > 1 { n = split($4, cs, ","); for (i = 1; i <= n; i++) if (cs[i] == c) { print $2; exit } }' port/units.tsv; }
zig_file_of() { grep -rlE "^/// java: $1\.[^ ]+\(" src/mc 2>/dev/null | head -1; }
fence() { printf '```%s\n' "$1"; cat "$2"; printf '```\n\n'; }

echo "# Dossier: unit \`$unit\` (layer $layer)"
echo
echo "Classes: ${classes[*]}. Port them into \`src/mc/\` following the rules below; the method"
echo "list says what each Java method is, where it is, and what is already done."
echo
cat port/RULES.md
echo
echo "## Method list"
echo
echo '```'
zig build port -- show "$unit" 2>/dev/null | cat
echo '```'
echo

declare -A seen=()
for c in "${classes[@]}"; do seen[$c]=1; done

echo "## Java sources"
echo
for c in "${classes[@]}"; do
  row="$(class_row "$c")"
  file="$(cut -f9 <<<"$row")"
  echo "### $c (client, \`$artifacts/$file\`)"
  fence java "$artifacts/$file"
  server="$artifacts/minecraft_server/src/net/minecraft/src/$c.java"
  if [[ "$(cut -f3 <<<"$row")" == "!=" && -f "$server" ]]; then
    echo "### $c: server differences (\`diff client server\`; the server build follows the server side)"
    echo '```diff'
    diff -u "$artifacts/$file" "$server" | tail -n +3
    echo '```'
    echo
  fi
done

echo "## Already ported Zig this unit uses"
echo
deps=()
for c in "${classes[@]}"; do
  row="$(class_row "$c")"
  super="$(cut -f5 <<<"$row")"
  IFS=, read -ra ds <<<"$(cut -f10 <<<"$row")"
  for d in "$super" "${ds[@]}"; do
    [[ "$d" == "-" || "$d" == java.* || -z "$d" || -n "${seen[$d]:-}" ]] && continue
    seen[$d]=1; deps+=("$d")
  done
done
missing=()
for d in "${deps[@]}"; do
  f="$(zig_file_of "$d")"
  if [[ -z "$f" ]]; then missing+=("$d ($(unit_of "$d"))"); continue; fi
  echo "### $d: \`$f\` (public surface)"
  echo '```zig'
  grep -nE '^(pub |[a-z_][a-z0-9_]*: |    pub fn |pub const [A-Z])' "$f"
  echo '```'
  echo
done
if ((${#missing[@]})); then
  echo "Not ported yet (stub what you need with \`// TODO(port: <unit>)\`, no marker):"
  printf -- '- %s\n' "${missing[@]}"
  echo
fi
echo "\`java\` module: \`Random\`, \`Math\`, \`StrictMath\`, \`int\`, \`string\`, \`oop\` (in \`src/java/\`)."
echo

if [[ "$examples" == "--examples" ]]; then
  echo "## Worked example (unit base-1, NibbleArray): port, fixture generator, parity test"
  echo
  echo "### src/mc/util/NibbleArray.zig"; fence zig src/mc/util/NibbleArray.zig
  echo "### ../oracle/src/oracle/fixtures/client/NibbleArray.java"; fence java ../oracle/src/oracle/fixtures/client/NibbleArray.java
  echo "### test/parity/NibbleArray.zig"; fence zig test/parity/NibbleArray.zig
  echo "### Fixture record API (\`test/parity/fixture.zig\`)"
  echo '```zig'
  grep -nE '^\s*pub fn|^pub const|^const Record|^pub const Record' test/parity/fixture.zig
  echo '```'
  echo
  echo "### Out API (\`../oracle/src/oracle/Out.java\`)"
  echo '```java'
  grep -nE '^\s*public ' ../oracle/src/oracle/Out.java
  echo '```'
fi
