#!/usr/bin/env bash
# Prints the dossier for one unit: everything a porting session needs, so it does not have to
# explore. It contains decompiled Java, so write it under port/logs/ (gitignored), never commit it.
#
#   tools/port-brief.sh <unit> [--examples]
#
#   --blocks-common  only what every block unit needs (rules, surfaces, example); the same text
#               for all of them, so the model server keeps it cached. <unit> is ignored.
#   --block     the rest of the dossier for a unit with only Block* classes
#   --examples  inline a complete worked example (port, fixture generator, parity test)
#   --session   what tools/port-loop.sh gives Claude: without what --session-common has, and with what
#               sessions used to look up themselves (World's hooks, stand-ins left for this unit)
#   --session-common  the part of it that is the same for every unit, for the system prompt, where it
#               stays cached from one session to the next. <unit> is ignored.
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

surface() { # class file note
  echo "### $1: \`$2\` ($3)"
  echo '```zig'
  grep -hE '^(pub |[a-z_][a-z0-9_]*: |    pub fn |pub const [A-Z])' "$2"
  echo '```'
  echo
}
test_apis() {
  echo "## Test APIs"
  echo
  echo '```'
  echo "// test/parity/fixture.zig"
  grep -hE '^\s*pub fn|^pub const' test/parity/fixture.zig
  echo "// ../oracle/src/oracle/Out.java (out.rec(name).i(1).ret().d(2.0).end())"
  grep -hE '^\s*(public )?(Out|Rec|void|static|public)[^;=]*\(.*\{' ../oracle/src/oracle/Out.java | sed 's/{.*//'
  echo "// src/java"
  for m in int Math StrictMath Random string FloatingDecimal oop; do
    echo "java.$m: $(grep -oE '^pub (inline )?fn [A-Za-z0-9_]+\([^)]*\)' "src/java/$m.zig" | sed -E 's/^pub (inline )?fn //' | paste -sd' ')"
  done
  echo 'java.HashMap(K, V, Ctx) / java.HashSet(K, Ctx), JDK 8 iteration order; `.empty`, deinit(gpa), put(gpa, k, v) !?V (set: add !bool), get(k) ?V, getPtr, containsKey (set: contains), remove(gpa, k), clear(gpa), count(), iterator() with next() ?*Node (.key, .value) and remove(gpa). Ctx: java.StringContext, java.IntegerContext, or a struct with hashCode(k) i32 and equals(a, b) bool. Keys are not copied.'
  echo '```'
  echo
}
common_classes=(Block Material World IBlockAccess AxisAlignedBB Entity EntityLiving EntityPlayer)

if [[ "$examples" == "--blocks-common" ]]; then
  echo "You port Minecraft b1.7.3 block classes from Java to Zig."
  echo
  cat port/RULES.md
  echo
  echo "## Ported Zig the blocks use"
  echo
  for c in "${common_classes[@]}"; do surface "$c" "$(find src/mc -name "$c.zig" | head -1)" "public surface"; done
  echo "java.Random: $(grep -oE '^pub (inline )?fn [A-Za-z0-9_]+\([^)]*\)' src/java/Random.zig | sed -E 's/^pub (inline )?fn //' | paste -sd' ')"
  echo
  echo "Block ids, \`Blocks.id.<name>\` (\`src/mc/block/Blocks.zig\`): $(sed -nE 's/^    pub const ([A-Za-z]+): i32 = ([0-9]+);/\1/p' src/mc/block/Blocks.zig | paste -sd' ')"
  echo
  echo "\`Item.<name>.shiftedIndex\` is \`Items.id.<name>\` (\`src/mc/item/Items.zig\`)."
  echo
  echo "## Worked example"
  echo
  echo "### BlockCactus.java"; fence java ../build-artifacts/minecraft/src/net/minecraft/src/BlockCactus.java
  echo "### src/mc/block/BlockCactus.zig"; fence zig src/mc/block/BlockCactus.zig
  exit
fi

if [[ "$examples" == "--session-common" ]]; then
  cat port/RULES.md
  echo
  test_apis
  echo "## src/java/oop.zig"; echo; fence zig src/java/oop.zig
  echo "## Worked example: a class that needs a world, its fixture generator and its parity test"
  echo
  echo "A generator makes a world without running its constructor (\`Unsafe.allocateInstance\` of a subclass"
  echo "that overrides what the class asks for). In Zig, \`World.hooks\` plays that part."
  echo
  echo "### ../oracle/src/oracle/fixtures/client/WorldChunkManager.java"; fence java ../oracle/src/oracle/fixtures/client/WorldChunkManager.java
  echo "### test/parity/WorldChunkManager.zig"; fence zig test/parity/WorldChunkManager.zig
  exit
fi

echo "# Dossier: unit \`$unit\` (layer $layer)"
echo
echo "Classes: ${classes[*]}. Port them into \`src/mc/\` following the rules below; the method"
echo "list says what each Java method is, where it is, and what is already done."
echo
[[ "$examples" == "--block" || "$examples" == "--session" ]] || cat port/RULES.md
echo
echo "## Method list"
echo
echo '```'
# One line per method: only what is not the default is spelled out.
zig build port -- show "$unit" 2>/dev/null | awk '
  function flush() { if (m != "") print m; m = "" }
  /^  \[/ { flush(); st = $0; sub(/^  \[/, "", st); sub(/ *\].*/, "", st)
    id = $0; sub(/^  \[[^]]*\] /, "", id); m = id (st == "todo" ? "" : "  [" st "]"); next }
  /^ +(java|zig|over)/ && m != "" { l = $0; sub(/^ +/, "", l)
    gsub(/ (client==server:yes|side:cs)/, "", l); m = m "  " l; next }
  /^   (client|server)/ { next }
  { flush(); if ($0 != "") print }
  END { flush() }'
echo '```'
echo

declare -A seen=()
for c in "${classes[@]}"; do seen[$c]=1; done
[[ "$examples" == "--block" ]] && for c in "${common_classes[@]}"; do seen[$c]=1; done

echo "## Java sources"
echo
for c in "${classes[@]}"; do
  row="$(class_row "$c")"
  file="$(cut -f9 <<<"$row")"
  echo "### $c (client, \`$artifacts/$file\`)"
  fence java "$artifacts/$file"
  server="$artifacts/minecraft_server/src/net/minecraft/src/$c.java"
  if [[ "$(cut -f3 <<<"$row")" == "!=" && -f "$server" ]]; then
    differing="$(awk -F'\t' -v c="$c" '$2 == c && ($6 == "!=" || $5 == "s") && $12 > 0 { print $12 "\t" $11 "\t" $1 }' port/manifest.tsv | sort -n)"
    if [[ -n "$differing" ]]; then
      echo "### $c: server versions of the methods that really differ (or exist only there)"
      echo "The rest of \`$server\` is the same code under other names."
      echo '```java'
      while IFS=$'\t' read -r at _ id; do
        echo "// $id"
        # from the signature above the first statement to the brace that closes the method
        awk -v at="$at" '{ l[NR] = $0 } END { s = at; while (s > 1 && l[s] !~ /^\t[^\t}]/) s--
          for (i = s; i <= NR; i++) { print l[i]; if (l[i] ~ /^\t}/ || (i == s && l[i] ~ /;[ \t]*$/)) break } }' "$server"
      done <<<"$differing"
      echo '```'
      echo
    fi
  fi
done

# What `super(...)` does with its arguments: the Zig surface below does not show it.
if [[ "$examples" != "--block" ]]; then
  for super in $(for c in "${classes[@]}"; do cut -f5 <<<"$(class_row "$c")"; done | sort -u); do
    file="$artifacts/minecraft/src/net/minecraft/src/$super.java"
    [[ -n "${seen[$super]:-}" || "$super" == Block || "$super" == Item || ! -f "$file" ]] && continue
    body="$(awk -v c="$super" '$0 ~ "^\t[a-z ]*" c "\\(.*\\{" { p = 1 } p { print } /^\t}/ { p = 0 }' "$file")"
    [[ -n "$body" ]] && { echo "### Constructors of the parent class $super (already ported)"; fence java /dev/stdin <<<"$body"; }
  done
fi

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
  note="public surface"
  if [[ -z "$f" ]]; then f="$(find src/mc -name "$d.zig" | head -1)"; note="partly a stub, public surface"; fi
  if [[ -z "$f" ]]; then missing+=("$d ($(unit_of "$d"))"); continue; fi
  echo "### $d: \`$f\` ($note)"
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

[[ "$examples" == "--block" ]] && exit

if [[ "$examples" == "--session" ]]; then
  # What other units left for this one: stubs with its name, by unit or by class.
  left="$(for n in "$unit" "${classes[@]}"; do grep -rnF "TODO(port: $n)" src/mc; done | sort -u | cut -c1-220)"
  if [[ -n "$left" ]]; then
    echo "## Left for this unit by others"
    echo
    echo "Stubs and stand-ins to replace now, together with what uses them:"
    echo '```'; echo "$left"; echo '```'
    echo
  fi
  if [[ -n "${seen[World]:-}" ]]; then
    echo "## How a test answers for the world: \`World.hooks\`"
    echo
    echo "A test sets the entries it needs (\`var vtable: World.Hooks.VTable = undefined;\`)."
    echo '```zig'
    awk '/pub const Hooks = struct/ { p = 1 } p { print } p && /^};/ { exit }' src/mc/world/World.zig
    echo '```'
    echo
  fi
fi

[[ "$examples" == "--session" ]] || test_apis

# What a person decided for this unit: names, representation, how to prove it.
if [[ -f "port/notes/$unit.md" ]]; then cat "port/notes/$unit.md"; echo; fi
if [[ "$layer" == 03-* || "$layer" == 05-* ]]; then
  echo "Block ids, \`Blocks.id.<name>\` (\`src/mc/block/Blocks.zig\`): $(sed -nE 's/^    pub const ([A-Za-z]+): i32 = ([0-9]+);/\1 \2/p' src/mc/block/Blocks.zig | paste -sd, | sed 's/,/, /g')"
  echo
fi

if [[ "$examples" == "--examples" && "$layer" == 03-* ]]; then
  echo "## Worked example: a block class"
  echo
  echo "### BlockCactus.java"; fence java ../build-artifacts/minecraft/src/net/minecraft/src/BlockCactus.java
  echo "### src/mc/block/BlockCactus.zig"; fence zig src/mc/block/BlockCactus.zig
fi
only_blocks=1
for c in "${classes[@]}"; do [[ "$c" == Block* ]] || only_blocks=""; done
if [[ "$examples" == "--examples" && "$layer" == 04-* ]]; then
  echo "## Worked example (ItemBed): port, fixture generator, parity test"
  echo
  echo "### ItemBed.java"; fence java ../build-artifacts/minecraft/src/net/minecraft/src/ItemBed.java
  echo "### src/mc/item/ItemBed.zig"; fence zig src/mc/item/ItemBed.zig
  echo "### ../oracle/src/oracle/fixtures/client/ItemBed.java"; fence java ../oracle/src/oracle/fixtures/client/ItemBed.java
  echo "### test/parity/ItemBed.zig"; fence zig test/parity/ItemBed.zig
elif [[ "$examples" == "--examples" && "${classes[*]}" == WorldGen?* ]]; then
  echo "## Worked example: a WorldGen class"
  echo
  echo "### WorldGenFlowers.java"; fence java ../build-artifacts/minecraft/src/net/minecraft/src/WorldGenFlowers.java
  echo "### src/mc/worldgen/WorldGenFlowers.zig"; fence zig src/mc/worldgen/WorldGenFlowers.zig
elif [[ "$examples" == "--examples" && "${classes[*]}" == NoiseGenerator?* ]]; then
  echo "## Worked example: two noise generators"
  echo
  for c in NoiseGeneratorPerlin NoiseGeneratorOctaves; do
    echo "### $c.java"; fence java ../build-artifacts/minecraft/src/net/minecraft/src/$c.java
    echo "### src/mc/worldgen/$c.zig"; fence zig src/mc/worldgen/$c.zig
  done
elif [[ "$examples" == "--examples" && "${classes[*]}" == MapGen?* ]]; then
  echo "## Worked example: the base class, and a class with the same kind of float arithmetic"
  echo
  echo "### MapGenBase.java"; fence java ../build-artifacts/minecraft/src/net/minecraft/src/MapGenBase.java
  echo "### src/mc/worldgen/MapGenBase.zig"; fence zig src/mc/worldgen/MapGenBase.zig
  echo "### WorldGenMinable.java"; fence java ../build-artifacts/minecraft/src/net/minecraft/src/WorldGenMinable.java
  echo "### src/mc/worldgen/WorldGenMinable.zig"; fence zig src/mc/worldgen/WorldGenMinable.zig
elif [[ "$examples" == "--examples" && -z "$only_blocks" ]]; then
  echo "## Worked example (unit base-1, NibbleArray): port, fixture generator, parity test"
  echo
  echo "### src/mc/util/NibbleArray.zig"; fence zig src/mc/util/NibbleArray.zig
  echo "### ../oracle/src/oracle/fixtures/client/NibbleArray.java"; fence java ../oracle/src/oracle/fixtures/client/NibbleArray.java
  echo "### test/parity/NibbleArray.zig"; fence zig test/parity/NibbleArray.zig
fi
