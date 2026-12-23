#!/usr/bin/env bash
# Porting loop on a local model (Ollama, or any OpenAI-compatible server such as llama.cpp or Strata). Same gate as tools/port-loop.sh: the port is
# committed only when build, tests, parity and `port -- check` pass. A unit the model cannot
# get green in --rounds attempts is reset and listed in port/logs/local-failed.txt, which
# tools/port-loop.sh (Claude) then picks up: run it with --skip "" as usual, these units are
# still todo.
#
#   tools/port-local.sh [--max N] [--until-layer NN] [--max-lines L] [--rounds R]
#                       [--claude [MODEL]] [--pending]
#                       [--model M] [--ctx TOKENS] [--host URL] [--strata [PRESET]]
#
#   --max-lines L  leave units with more Java lines than L to Claude (default 400)
#   --rounds R     at most R attempts per unit, each one fed the previous errors (default 12); the
#                  unit is given up earlier when the same error comes back three times
#   --claude [MODEL]  hand a unit the local model cannot do to Claude at once (one session of
#                  tools/port-loop.sh --unit; default claude-sonnet-5-6). What Claude cannot do
#                  either stays in local-failed.txt. When the usage limit is reached the local
#                  model goes on alone and Claude is tried again an hour later.
#   --pending      with --claude: first give Claude the units already in local-failed.txt (they
#                  count for --max)
#   --model M      Ollama model (default qwen3-coder:30b)
#   --ctx TOKENS   context window passed to Ollama (default 32768)
#   --llama        use the llama.cpp server on port 8080 (`qwen4-serve cpu`), with the sampling
#                  settings the server was started with
#   --strata       use the Strata server instead: port and API key come from the launch preset in
#                  ~/.config/strata/launch-presets (PRESET: file name; default the most recent),
#                  the model name from its /v1/models. Any other OpenAI-compatible server: --host
#                  URL --openai, with the key in $PORT_LOCAL_KEY.
#
# Requirements: on main, clean trees here and in ../oracle, `ollama serve` running with the model
# pulled. Logs: port/logs/<unit>.local.log (the whole conversation, as JSON).
set -uo pipefail
cd "$(dirname "$0")/.."
source tools/port-lib.sh

max=100000; until=""; max_lines=400; rounds=12; claude=""; pending=""; claude_after=0
model="qwen3-coder:30b"; ctx=32768; host="http://localhost:11434"; api=ollama; sampling='{"temperature": 0.2}'; key="${PORT_LOCAL_KEY:-}"; strata=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --max) max="$2"; shift ;;
    --until-layer) until="$2"; shift ;;
    --max-lines) max_lines="$2"; shift ;;
    --rounds) rounds="$2"; shift ;;
    --model) model="$2"; shift ;;
    --ctx) ctx="$2"; shift ;;
    --host) host="$2"; shift ;;
    --openai) api=openai ;;
    --claude) claude=claude-sonnet-5-6; if [[ "${2:-}" != "" && "${2:0:2}" != "--" ]]; then claude="$2"; shift; fi ;;
    --pending) pending=1 ;;
    --llama) api=openai; host="http://localhost:8080"; sampling='{}' ;;
    --strata) strata=1; if [[ "${2:-}" != "" && "${2:0:2}" != "--" ]]; then strata="$2"; shift; fi ;;
    *) echo "unknown option $1" >&2; exit 2 ;;
  esac
  shift
done

[[ "$(git branch --show-current)" == "main" ]] || { echo "the port works on main" >&2; exit 2; }
if [[ -n "$strata" ]]; then
  presets=~/.config/strata/launch-presets
  if [[ "$strata" == 1 ]]; then preset="$(ls -t "$presets"/*.json | head -1)"; else preset="$presets/$strata"; fi
  [[ -f "$preset" ]] || { echo "no Strata preset $preset" >&2; exit 2; }
  api=openai; host="http://localhost:$(jq -r '.port // 8080' "$preset")"; key="$(jq -r '.api_key // empty' "$preset")"
fi
auth=(); [[ -n "$key" ]] && auth=(-H "Authorization: Bearer $key")
if [[ "$api" == openai ]]; then
  served="$(curl -sf "${auth[@]}" "$host/v1/models" | jq -r '.data[0].id // empty')" \
    || { echo "no OpenAI-compatible server answering at $host (is the model launched?)" >&2; exit 2; }
  [[ -n "$strata" || "$model" == "qwen3-coder:30b" ]] && model="${served:-$model}"
else
  curl -sf "$host/api/tags" >/dev/null || { echo "ollama is not answering at $host (ollama serve)" >&2; exit 2; }
fi
mkdir -p port/logs

# The checks run code the model wrote: cap their memory and time.
# The model runs on the GPU and waits while the checks run, so they get the whole CPU.
guard=(systemd-run --user --scope -q -p MemoryMax=12G -p MemorySwapMax=0 timeout -k 10 900)
jobs=()
"${guard[@]}" true || { echo "systemd-run --user --scope does not work in this session" >&2; exit 2; }

# Synced to disk line by line, so the last lines survive a machine crash.
trace_file=port/logs/local-trace.log
trace() { echo "$(date +%T.%N | cut -c1-12) $*" >>"$trace_file"; sync -d "$trace_file"; }
sample() {
  local hw
  hw="$(ls -d /sys/class/drm/card*/device/hwmon/hwmon* 2>/dev/null | head -1)"
  while kill -0 $$ 2>/dev/null; do
    trace "gpu $(($(cat "$hw/power1_average" 2>/dev/null || echo 0) / 1000000)) W, junction $(($(cat "$hw/temp2_input" 2>/dev/null || echo 0) / 1000)) C, cpu load $(cut -d' ' -f1 /proc/loadavg), free RAM $(awk '/MemAvailable/ { print int($2 / 1024) }' /proc/meminfo) MB"
    sleep 1
  done
}
[[ -s "$trace_file" ]] && mv "$trace_file" "$trace_file.old"
sample & sampler=$!
trap 'kill $sampler 2>/dev/null' EXIT
failed_file=port/logs/local-failed.txt
touch "$failed_file"

read -r -d '' format <<'EOF'
## Your task

Port this unit. Reply with complete files only, each one in exactly this form and nothing
else around them (no markdown fences, no explanations):

=== FILE: <path>
<the whole file>
=== END

Allowed paths:
- `src/mc/<folder>/<Class>.zig` for each class of the unit (folder: the one the rules and the
  method list imply; `util` for helpers and value types).
- `../oracle/src/oracle/fixtures/client/<Class>.java`, the fixture generator, package
  `oracle.fixtures`, shaped like the NibbleArray example.
- `test/parity/<Class>.zig`, the parity test, shaped like the NibbleArray example.

In the generator, call the game's class by its full name (`net.minecraft.src.<Class>`) when the
generator has the same name. When it touches items, blocks, recipes or entities, the first line of
`run` is `net.minecraft.src.Block.blocksList.getClass();`: the game crashes with an
ExceptionInInitializerError when `Item` loads before `Block`.

Registration in `src/mc/root.zig` and `test/parity/root.zig` is done for you. Every Java method
in the method list needs its `/// java: <id>` marker with the exact id shown there. When you
get errors back, answer with the corrected complete files (only the ones that change).

A file outside this unit cannot be replaced. When a stub (its file says `TODO(port: ...)`) lacks
something you call, add it to the end of that file, with the body `@panic("TODO(port: <unit>)")`:

=== APPEND: src/mc/<folder>/<Class>.zig
<only new functions that exist in the Java class, no fields; the imports are added for you>
=== END

A type those functions name that has no file yet is a new stub: send it whole with === FILE:.
EOF

read -r -d '' format_blocks <<'EOF'
## Blocks: how they are checked

`test/parity/BlockBehaviour.zig` already runs every block class against 18650 recorded calls of
the real game (world changes, random draws, results, bounds), so for `Block*` classes write
**only the Zig class**: no fixture generator, no parity test. `Block.Kind` gets its tag and
`Blocks.zig` creates the instances by itself, calling `init(self, kind, <the Java constructor
arguments>)`. So `init` always takes `kind: Block.Kind` second, passes it to the super
constructor, and sets every field the class adds (the memory is not initialised). A `Block`
field is `self.base.<field>` (one more `.base` per level). `Block.sand.blockID` is
`Blocks.id.sand` (ids keep the Java spelling: `Blocks.id.stairSingle`); `Block.fire` is `Block.blocksList[Blocks.id.fire].?`. `var1.multiplayerWorld`
is `world.isMultiplayerWorld()`. Calls on `this` that a subclass may override go through
`oop.virtual`. Overrides need exactly the parameter and return types `Block.zig` declares.
Classes of the unit that are not blocks still need their fixture and parity test.
EOF

read -r -d '' format_worldgen <<'EOF'
## WorldGen classes: how they are checked

`test/parity/WorldGenBehaviour.zig` already runs every `WorldGen*` class in 1120 recorded worlds of
the real game (world changes, random draws, result, chests), so write **only
`src/mc/worldgen/<Class>.zig`**: no fixture generator, no parity test (this replaces what is said
about them above). The shape is that of the WorldGenFlowers example:
- `pub const Base = WorldGenerator;`, the field `base: WorldGenerator`, and `init(self, <the Java
  constructor arguments>) void`, which calls `self.base.init()`, sets `self.base.kind = .<name>` (the
  tag is added for you) and every field the class adds: the memory is not initialised.
- `generate(self, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool`, also when Java
  changes its parameters: copy them to a `var`. `func_517_a` is `setGeneratorPosition(self, f64, f64, f64) void`.
- Draw the random numbers in Java's order, also inside conditions: `a() && b()` draws b only when a holds.
- Methods of blocks and materials go through `oop.virtual`, or air and liquids answer wrong:
  `oop.virtual(Material, "isSolid", world.getBlockMaterial(x, y, z), .{})`,
  `oop.virtual(Block, "canBlockStay", Block.blocksList[@intCast(id)].?, .{ world, x, y, z })`.
- `Block.stone.blockID` is `Blocks.id.stone`; `Material.water` compares as a pointer;
  `scheduledUpdatesAreImmediate` is `world.scheduled_updates_are_immediate`.
- Java computes in `float` until something is a `double`: keep every cast where Java has it.
EOF

read -r -d '' format_terrain <<'EOF'
## Noise generators and MapGen classes: how they are checked

`test/parity/TerrainBehaviour.zig` already compares these classes with 816 recorded results of the
real game, bit for bit, so write **only `src/mc/worldgen/<Class>.zig`**: no fixture generator, no
parity test (this replaces what is said about them above). It calls exactly these functions:
- `NoiseGenerator2`: `init(rand: *java.Random) NoiseGenerator2`, the fields `x_coord`, `y_coord`,
  `z_coord` (`field_4292_a`, `field_4291_b`, `field_4297_c`), and `populateNoiseArray(self: *const
  NoiseGenerator2, out: []f64, x: f64, z: f64, x_size: i32, z_size: i32, x_scale: f64, z_scale: f64,
  amplitude: f64) void` (`func_4157_a`, which adds to what `out` holds).
- `NoiseGeneratorOctaves2`: `init(rand: *java.Random, count: i32) NoiseGeneratorOctaves2`,
  `generateNoise(self: *const NoiseGeneratorOctaves2, out: []f64, x: f64, z: f64, x_size: i32, z_size:
  i32, x_scale: f64, z_scale: f64, lacunarity: f64) void` (`func_4112_a`) and `generateNoiseGain`, the
  same with `gain: f64` at the end (`func_4111_a`). The caller always passes `out`, so nothing is
  allocated: it is cleared with `@memset(out, 0.0)`. The generators are an array of 16 in the struct.
- `MapGenCaves`, `MapGenCavesHell`: `pub const Base = MapGenBase;`, the field `base: MapGenBase`,
  `init(self: *MapGenCaves) void` (it calls `self.base.init()` and then sets `self.base.kind = .<name>`;
  the tag is added for you), and an override `recursiveGenerate(self: *MapGenCaves, world: *World, x:
  i32, z: i32, chunk_x: i32, chunk_z: i32, blocks: []i8) void` (`func_868_a`) with exactly those
  types. The other two methods are functions of the class: give them names that say what they do
  (`carveRoom`, `carveTunnel`). `this.rand` is `self.base.rand`, `field_1306_a` is `self.base.range`.
Translate the arithmetic literally, one Java statement per Zig statement, with the Java's order and
parentheses: another order gives other bits.
- A `float` expression stays `f32` until Java casts it or mixes it with a `double`:
  `(double)(a * b)` is `@as(f64, a * b)` for f32 `a`, `b` (f32 widens to f64 by itself; `@floatFromInt` is
  only for ints). `(float)Math.PI` is `@as(f32, std.math.pi)`. `x *= 0.92F` is `x *= 0.92` for an f32 `x`.
- `(int)d` is `java.int.d2i(d)`. `MathHelper.floor_double` is `MathHelper.floorDouble`.
- Parameters Java changes are copied to a `var` first. A Java `for` whose body changes the counter is
  a `while` with `: (i += 1)`. A labelled exit or `break` leaves the same loop as in Java.
- Blocks are `[]i8`: `blocks[@intCast(index)] == Blocks.id.stone` compares directly; to store an id,
  `blocks[@intCast(index)] = @intCast(Blocks.id.lavaMoving)`.
EOF

read -r -d '' format_zig <<'EOF'
## Zig

Zig errors to avoid: `@floatFromInt`/`@intCast` need a result type (`@as(f64, @floatFromInt(x)) + 0.5`);
array indices are `usize` (`table[@intCast(dir)]`); a local that is never reassigned is `const`; an
unused parameter is named `_` and an unused result is discarded with `_ =`; a parameter cannot be
assigned to, copy it to a `var`; import every type a file names; Java `/` and `%` on ints are
`@divTrunc` and `@rem`.
A `*EntityPlayer` where an `*Entity` is expected is `&player.base.base`, an `*EntityLiving` is
`&player.base` (one `.base` per level; the same for items and blocks). Float arithmetic uses plain
`+ - * /`; the wrapping `+% -% *%` are only for ints. An expression of bare literals
is a `comptime_float`, more precise than Java's `double`, and its last bits differ: type one operand of
each operation (`@sqrt(@as(f64, 3.0))`, `@as(f32, 0.5) * x`). Call only functions the listed surfaces
declare. Only the file's own struct has `@This()`; no two members share a name.

This is Zig 0.17: these changed since the versions you know, and the old forms do not compile.
- Lists: `std.ArrayList(T)` keeps no allocator. Start it with `.empty` (`list: std.ArrayList(T) = .empty,`),
  never `.init(gpa)`, `.{}` or `.{ .items = ... }`. Every call that may allocate or free takes it:
  `try list.append(gpa, x)`, `try list.insert(gpa, i, x)`, `list.deinit(gpa)`. Without it:
  `list.orderedRemove(i)`, `list.clearRetainingCapacity()`, `list.items.len`.
- Maps: `std.StringHashMapUnmanaged(V) = .empty`, `try map.put(gpa, k, v)`, `map.get(k)`; a `HashMap` whose
  order Java iterates is `java.HashMap`.
- Time: `std.time` only has constants. `System.currentTimeMillis()` is
  `@as(i64, @intCast(@divFloor(std.Io.Clock.now(.real, io).nanoseconds, std.time.ns_per_ms)))`, `System.nanoTime()` is
  `@as(i64, @intCast(std.Io.Clock.now(.awake, io).nanoseconds))`. `io: std.Io` is a parameter of `init` kept in
  a field; in a test it is `std.testing.io`. Never put a constant where Java reads the clock.
- `std.net` is `std.Io.net`; `std.Thread.Mutex` is `std.Io.Mutex` (`.init`, `lockUncancelable(io)`, `unlock(io)`).
- All the values of an enum: `std.enums.values(E)`. An array of one value: `@splat(false)`.
- Only a `?*T` can be compared with `null` or unwrapped with `.?`. A `switch` needs an enum or an int.
- `@import` only files the dossier lists with their path, or that you send in the same reply: a class
  under "Not ported yet" has no file until you send its stub.
- A line `// TODO(port: <unit>)` is followed by `@panic("TODO(port: <unit>)");`, also in a `void` function.
  Port the statements before the missing one; do not leave out the whole body.
EOF

read -r -d '' format_java <<'EOF'
## Java errors to avoid in the generator

- It is in package `oracle.fixtures`, where other generators have the names of game classes
  (`ItemStack`, `World`...): write `net.minecraft.src.<Class>` for every game class, always.
- A record is one chain that starts at `out.rec("name")`: `out` itself has no `i`, `s`, `z` or `ret`.
- Use only methods and fields seen in the Java sources above, with the same parameters. A `private` or
  `protected` one needs reflection: `getDeclaredMethod(name, types...)` or `getDeclaredField(name)`, then
  `setAccessible(true)`. `run` may throw, so declare it and do not catch.
- An abstract class is tested through a subclass that implements all its abstract methods.
- A test of a few constants proves nothing: record the methods that compute or change something, with
  many inputs, and the state they leave.
EOF

skip_list() { paste -sd, "$failed_file"; }

register_block() { # zig file of a class that Block.<clinit> instantiates: its tag in Block.Kind
  local name; name="$(basename "$1" .zig)"
  grep -q "has(\"$name\")" src/mc/block/Blocks.zig || return 0
  grep -q "^    $name,$" src/mc/block/Block.zig && return
  sed -i -e "/^pub const Kind = enum {/,/^};/{s/^    plain,\$/    plain,\n    $name,/;s/^            \.plain => Block,\$/            .plain => Block,\n            .$name => @import(\"$name.zig\"),/}" src/mc/block/Block.zig
}

own_file() { # path: may the model write this whole file? New ones and those of the unit's classes
  git cat-file -e "HEAD:$1" 2>/dev/null || return 0
  own_class "$1"
}

# The recorded test that already runs all the classes of a unit, if there is one: such a unit is just
# the Zig classes.
common_test() { # unit
  local t c ok
  for t in WorldGenBehaviour TerrainBehaviour; do
    ok=1
    for c in $(awk -F'\t' -v u="$1" '$2 == u { print $4 }' port/units.tsv | tr ',' ' '); do
      grep -q "^$c"$'\t' "test/parity/fixtures/$t.tsv" || ok=""
    done
    [[ -n "$ok" ]] && { echo "$t"; return 0; }
  done
  return 1
}

common_format() { # test
  case "$1" in WorldGenBehaviour) echo "$format_worldgen" ;; TerrainBehaviour) echo "$format_terrain" ;; esac
}

own_class() { # path: is it the file of a class of the unit?
  local name; name="$(basename "$1" .zig)"
  awk -F'\t' -v u="$unit" '$2 == u { print $4 }' port/units.tsv | tr ',' '\n' | grep -qxF "$name"
}

apply_append() { # path body: the committed stub plus the declarations of the latest reply
  if [[ "$1" == src/mc/*.zig ]] && ! git cat-file -e "HEAD:$1" 2>/dev/null; then
    echo "$1: does not exist yet, so APPEND cannot extend it; send it whole with === FILE:"; return
  fi
  if [[ "$1" != src/mc/*.zig || "$1" == *..* ]] || ! git show "HEAD:$1" 2>/dev/null | grep -q 'TODO(port'; then
    echo "$1: APPEND only works on stub files under src/mc"; return
  fi
  # Kept here and applied after every file of the reply is in place: imports look for them.
  { echo "=== APPEND: $1"; cat "$2"; echo; echo "=== END"; } >"$appended/${1//\//_}"
}

apply_appends() { # every APPEND of the unit, again: the type an earlier one lacked may be here now
  local f body path; body="$(mktemp)"
  for f in "$appended"/*; do
    [[ -f "$f" ]] || continue
    path="$(sed -n '1s/^=== APPEND: //p' "$f")"
    sed '1d;$d' "$f" >"$body"
    python3 tools/port-append.py "$path" "$body" 2>&1
  done
  rm -f "$body"
}

hollow() { # prints what would pass the checks without proving anything
  local f name
  while read -r f; do
    [[ -f "$f" || "$f" == *.java ]] || continue
    case "$f" in
      *.java) name="$(basename "$f" .java)"
        if [[ -f "test/parity/fixtures/$name.tsv" ]] && ! grep -qv '^#' "test/parity/fixtures/$name.tsv"; then
          echo "$f: error: it recorded nothing, so the port is not checked. Emit records of the real game's behaviour; it runs the real classes, none is a stub there"
        fi ;;
      src/mc/*) awk -v f="$f" '
          todo && /^ *\/\// { next }
          todo && !/@panic\(/ { print f ":" todo ": error: a missing dependency must @panic(\"TODO(port: <unit>)\"), never return a value or do nothing" }
          { todo = /^ +\/\/ TODO\(port/ ? NR : 0 }' "$f" ;;
    esac
  done <"$written"
}

apply_reply() { # reply-file → writes files, prints problems; sets fixtures=() and zigs=()
  local out; out="$(mktemp -d)"
  awk -v dir="$out" '
    /^=== (FILE|APPEND): / { mode = $2; path = $0; sub(/^=== [A-Z]+: /, "", path); gsub(/[ \t\r]+$/, "", path); n++; f = dir "/" n
      print path > (dir "/" n ".path"); close(dir "/" n ".path"); print mode > (dir "/" n ".mode"); close(dir "/" n ".mode"); printf "" > f; next }
    /^=== END/ { close(f); f = ""; next }
    f != "" { print >> f }' "$1"
  fixtures=(); zigs=()
  local p path
  for p in "$out"/*.path; do
    [[ -e "$p" ]] || { echo "the reply contained no === FILE: blocks"; break; }
    path="$(cat "$p")"; body="${p%.path}"
    sed -i -e '1{/^```/d}' -e '${/^```/d}' "$body"
    case "$path" in
      src/mc/root.zig|test/parity/root.zig|test/parity/fixture.zig) echo "$path: not allowed, registration is automatic"; continue ;;
      test/parity/*|../oracle/*) [[ -n "$common_test" ]] && continue ;;& # the common test does that
      src/mc/*.zig|test/parity/*.zig) ;;
      ../oracle/src/oracle/fixtures/client/*.java) ;;
      *) echo "$path: not an allowed path"; continue ;;
    esac
    [[ "${path#../oracle/}" == *..* ]] && { echo "$path: not allowed"; continue; }
    if [[ "$(cat "$body.mode")" == APPEND: ]]; then apply_append "$path" "$body"; zigs+=("$path"); continue; fi
    if [[ "$path" == *.zig ]] && ! own_file "$path"; then echo "$path: belongs to another unit, not replaced (use APPEND for a stub)"; continue; fi
    mkdir -p "$(dirname "$path")"; cp "$body" "$path"
    grep -qxF "$path" "$written" || echo "$path" >>"$written"
    case "$path" in
      *.java) fixtures+=("$(basename "$path" .java)") ;;
      src/mc/*) zigs+=("$path"); register "$path"; register_block "$path" ;;
      test/parity/*) zigs+=("$path"); register_test "$path" ;;
    esac
  done
  rm -rf "$out"
  apply_appends
  local own=(); mapfile -t own < <(grep '^src/mc/.*\.zig$' "$written" | while read -r p; do own_class "$p" && echo "$p"; done)
  ((${#own[@]})) && python3 tools/register-kind.py "${own[@]}"
  # Formatted before the fixes, which expect it, and after them; only the second one may complain.
  ((${#zigs[@]})) && zig fmt "${zigs[@]}" >/dev/null 2>&1
  mapfile -t own < <(grep '\.zig$' "$written")
  ((${#own[@]})) && python3 tools/zig-autofix.py "${own[@]}"
  ((${#zigs[@]})) && zig fmt "${zigs[@]}" 2>&1 | grep -v "^src/\|^test/" | head -20
  # Every generator of the unit, not only those of this reply: one that failed in an earlier round
  # has no recorded file yet. One call, since they are all compiled together anyway.
  mapfile -t fixtures < <(sed -nE 's|^\.\./oracle/.*/([^/]+)\.java$|\1|p' "$written")
  if ((${#fixtures[@]})); then
    python3 tools/java-autofix.py $(grep "\.java$" "$written") 2>/dev/null
    "${guard[@]}" ../oracle/fixture.sh "${fixtures[@]}" >/tmp/port-local-fixture.$$ 2>&1 ||
      { echo "../oracle/fixture.sh ${fixtures[*]} failed:"; grep -v '^Note: ' /tmp/port-local-fixture.$$ | head -60; }
  fi
  rm -f /tmp/port-local-fixture.$$
  return 0
}

fixed_failure() { # unit: quick_failure, after fixing the compile errors that need no model
  local i out own=()
  mapfile -t own < <(grep '\.zig$' "$written")
  for ((i = 0; ; i++)); do
    out="$(quick_failure "$1")" && return 0
    ((i < 12 && ${#own[@]})) && python3 tools/zig-autofix.py --errors - "${own[@]}" <<<"$out" || break
    python3 tools/zig-autofix.py "${own[@]}" >/dev/null
    trace "$1: compile error fixed without the model"
  done
  echo "$out"; return 1
}

ask() { # messages-file reply-file
  if [[ "$api" == openai ]]; then
    jq -n --arg model "$model" --argjson sampling "$sampling" --argjson extra "$extra" --slurpfile msgs "$1" \
      '{model: $model, messages: $msgs[0], stream: false, max_tokens: 32768} + $sampling + $extra' |
      curl -sf "${auth[@]}" -H "Content-Type: application/json" "$host/v1/chat/completions" -d @- |
      jq -r '.choices[0].message.content // empty' >"$2"
    return
  fi
  jq -n --arg model "$model" --argjson ctx "$ctx" --slurpfile msgs "$1" \
    '{model: $model, messages: $msgs[0], stream: false, options: {num_ctx: $ctx, temperature: 0.2}}' |
    curl -sf "$host/api/chat" -d @- | jq -r '.message.content' >"$2"
}

add_msg() { # messages-file role content-file
  jq --arg role "$2" --rawfile content "$3" '. + [{role: $role, content: $content}]' "$1" >"$1.new" && mv "$1.new" "$1"
}

block_static="<init> tickRate isOpaqueCube renderAsNormalBlock getRenderType isCollidable canProvidePower getRenderBlockPass getRenderColor getBlockTextureFromSide getBlockTextureFromSideAndMetadata idDropped quantityDropped damageDropped canCollideCheck"
block_checked="$block_static updateTick randomDisplayTick onNeighborBlockChange onBlockAdded onBlockRemoval onBlockPlaced onBlockDestroyedByPlayer onBlockDestroyedByExplosion dropBlockAsItemWithChance playBlock setBlockBoundsBasedOnState setBlockBoundsForItemRender canPlaceBlockAt canPlaceBlockOnSide canBlockStay isPoweringTo isIndirectlyPoweringTo shouldSideBeRendered getIsBlockSolid getBlockTexture getBlockBrightness colorMultiplier getSelectedBoundingBoxFromPool getCollisionBoundingBoxFromPool getCollidingBoundingBoxes collisionRayTrace"

mark_verified() { # unit: verified only where a passing fixture records the method by name
  local cls id name tsv block
  while IFS=$'\t' read -r id cls name; do
    grep -qF -- "$id"$'\tna\t' port/status.tsv && continue
    for tsv in test/parity/fixtures/"$cls".tsv test/parity/fixtures/"$cls".server.tsv; do
      [[ -f "$tsv" ]] || continue
      if cut -f1 "$tsv" | grep -qxF -e "$name" -e "$cls.$name"; then
        zig build port -- mark "$id" verified --evidence "parity:$cls" >/dev/null 2>&1; break
      fi
    done
    # The common tests run every method of each class they have records of.
    for tsv in WorldGenBehaviour TerrainBehaviour; do
      grep -q "^$cls"$'\t' "test/parity/fixtures/$tsv.tsv" && zig build port -- mark "$id" verified --evidence "parity:$tsv" >/dev/null 2>&1
    done
    # Blocks: BlockBehaviour runs these methods on an instance of every class in Block.Kind.
    if grep -q "^    $cls,$" src/mc/block/Block.zig && [[ " $block_checked " == *" $name "* ]]; then
      block="$(sed -nE "s/.*new\(\"$cls\", \.\{ *id\.([A-Za-z]+).*/\1/p" src/mc/block/Blocks.zig | head -1)"
      block="$(sed -nE "s/.*pub const ${block:-cloth}: i32 = ([0-9]+);/\1/p" src/mc/block/Blocks.zig)"
      if [[ " $block_static " == *" $name "* ]] || grep -qP "^$name\ti:$block\t" test/parity/fixtures/BlockBehaviour.tsv; then
        zig build port -- mark "$id" verified --evidence "parity:BlockBehaviour" >/dev/null 2>&1
      fi
    fi
  done < <(zig build port -- show "$1" 2>/dev/null | awk '/^== /{c=$2} /^  \[/{id=$NF; m=id; sub(/^[^.]*\./,"",m); sub(/\(.*/,"",m); print id "\t" c "\t" m}')
  # A class row with every method verified on its own applies to nothing, and `check` rejects it.
  local row
  while read -r row; do
    awk -F'\t' -v r="$row" '$1 != r' port/status.tsv >port/status.tsv.new && mv port/status.tsv.new port/status.tsv
  done < <(zig build port -- check 2>&1 | sed -nE "s/^error: status.tsv: row '([^']+)' applies to no method.*/\1/p")
}

ask_claude() { # unit: 0 when Claude ported and committed it
  [[ -n "$claude" ]] || return 1
  (( $(date +%s) >= claude_after )) || { echo "   Claude is paused until $(date -d "@$claude_after" +%H:%M) (usage limit)"; return 1; }
  local note="port/logs/$1.claude-note.md" code common
  {
    if [[ -s "port/logs/$1.local.log" ]]; then
      echo "A local model already failed at this unit and its files were discarded. Its last errors (the whole conversation is in port/logs/$1.local.log, long):"
      echo; awk '/^### round .*: feedback/ { t = "" } { t = t $0 "\n" } END { printf "%s", t }' "port/logs/$1.local.log" | head -n 40
    fi
    echo; echo "What the unit needs from classes not ported yet: add the missing function to the stub with the body \`@panic(\"TODO(port: <unit>)\")\`, never an invented body, field or global. Never change recorded fixture data."
    if [[ "$(layer_of "$1")" == 03 ]]; then
      echo; echo "$format_blocks"; echo
      echo "In this session nothing is registered for you: add the class to \`src/mc/root.zig\` and, when \`Blocks.zig\` instantiates it, its tag to \`Block.Kind\` in \`Block.zig\`. Methods BlockBehaviour exercises are verified with the evidence \`parity:BlockBehaviour\`."
    fi
    if common="$(common_test "$1")"; then
      echo; common_format "$common"; echo
      echo "In this session nothing is registered for you: add the class to \`src/mc/root.zig\` and, when its root class has a \`Kind\`, its tag there. Its methods are verified with the evidence \`parity:$common\`."
    fi
  } >"$note"
  trace "$1: asking Claude"
  tools/port-loop.sh --unit "$1" --model "$claude" --note "$note"; code=$?
  (( code == 4 )) && claude_after=$(( $(date +%s) + 3600 ))
  return $code
}

give_up() { # unit: Claude's turn, or the list
  # Committed, but `next` would still return it (methods left to do): list it, or it repeats forever.
  ask_claude "$1" && [[ "$(zig build port -- next --skip "$(skip_list)" 2>/dev/null)" != "$1" ]] && return
  grep -qxF "$1" "$failed_file" || echo "$1" >>"$failed_file"
}

n=0
if [[ -n "$claude" && -n "$pending" ]]; then
  mapfile -t units <"$failed_file"
  for unit in "${units[@]}"; do
    [[ -n "$unit" ]] && (( n < max && $(date +%s) >= claude_after )) || continue
    ((++n))
    require_clean
    ask_claude "$unit" || continue
    grep -vxF "$unit" "$failed_file" >"$failed_file.new"; mv "$failed_file.new" "$failed_file"
  done
fi

for (( ; n < max; n++)); do
  require_clean
  skip="$(skip_list)"
  unit="$(zig build port -- next ${skip:+--skip "$skip"} 2>/dev/null)" || { echo "no units left"; break; }
  if [[ -n "$until" ]] && (( 10#$(layer_of "$unit") > 10#$until )); then
    echo "next unit $unit is past layer $until; stopping"; break
  fi
  lines="$(awk -F'\t' -v u="$unit" '$2 == u { print $3 }' port/units.tsv)"
  if (( lines > max_lines )); then
    echo "== $unit: $lines Java lines, left for Claude"; : >"port/logs/$unit.local.log"; give_up "$unit"; continue
  fi

  start="$(git rev-parse HEAD)"
  log="port/logs/$unit.local.log"
  msgs="port/logs/$unit.local.json"
  echo "== $(date +%T) unit $unit ($lines Java lines) with $model"
  common_test="$(common_test "$unit")" || common_test=""
  { tools/port-brief.sh "$unit" --examples; echo; echo "$format"; [[ "$(layer_of "$unit")" == 03 ]] && { echo; echo "$format_blocks"; }; if [[ -n "$common_test" ]]; then echo; common_format "$common_test"; else echo; echo "$format_java"; fi; echo; echo "$format_zig"; } >"port/logs/$unit.brief.md"
  written="port/logs/$unit.local.files"; : >"$written"; : >"$log"
  appended="port/logs/$unit.local.appended"; rm -rf "$appended"; mkdir -p "$appended"
  # Units with only blocks: the constant part goes first, as the system message, which the server
  # keeps cached between units.
  pure=1; IFS=, read -ra unit_classes <<<"$(awk -F'\t' -v u="$unit" '$2 == u { print $4 }' port/units.tsv)"
  for c in "${unit_classes[@]}"; do [[ "$c" == Block* ]] || pure=""; done
  common=port/logs/blocks.common.md
  if [[ -n "$pure" ]]; then
    { tools/port-brief.sh "$unit" --blocks-common; echo; echo "$format"; echo; echo "$format_blocks"; echo; echo "$format_zig"; } >"$common"
    { tools/port-brief.sh "$unit" --block; echo; echo "Port these classes now: ${unit_classes[*]}. Only the === FILE: (and === APPEND:) blocks."; } >"port/logs/$unit.brief.md"
  fi
  start_msgs() {
    echo '[]' >"$msgs"
    [[ -n "$pure" ]] && add_msg "$msgs" system "$common"
    add_msg "$msgs" user "port/logs/$unit.brief.md"
  }
  start_msgs

  # Each retry sends the dossier, the files as they stand, the latest errors and one line about each
  # earlier round, so the context (and the server's memory) stays bounded however many rounds it takes.
  ok=""; quick=""; past=""; declare -A seen=()
  for ((round = 1; round <= rounds; round++)); do
    reply="$(mktemp)"; errors=""
    trace "$unit round $round: asking the model"
    # Blocks are checked against the real game, so the first attempt goes without thinking.
    extra='{}'; [[ -n "$pure$common_test" && "$sampling" == '{}' && $round == 1 || -n "$quick" ]] && extra='{"chat_template_kwargs": {"enable_thinking": false}, "temperature": 0.3}'
    if ! ask "$msgs" "$reply" || [[ ! -s "$reply" ]]; then
      echo "   round $round: no answer from the model"; rm -f "$reply"
      # A dead server must not send every unit left to Claude.
      if ! curl -sf -m 20 "${auth[@]}" "$host/$([[ "$api" == openai ]] && echo v1/models || echo api/tags)" >/dev/null; then
        echo "the model server at $host is down; stopping"; reset_to "$start"; exit 3
      fi
      break
    fi
    { echo "### round $round: reply"; cat "$reply"; echo; } >>"$log"
    trace "$unit round $round: reply received"
    sleep 5
    trace "$unit round $round: applying files and recording fixtures"
    problems="$(apply_reply "$reply")"
    rm -f "$reply"
    zig build port -- mark "$unit" ported >/dev/null 2>&1
    # The unit's own checks first (about 9 s), then everything (about 22 s) only when they pass.
    if [[ -z "$problems" ]]; then
      errors="$(fixed_failure "$unit")"; bad=$?
      empty="$(hollow)"
      if ((bad == 0)) && [[ -z "$empty" ]] && errors="$(first_failure)"; then ok=1; break; fi
      errors+="${empty:+${errors:+$'\n'}$empty}"
    fi
    # The first real error, without its position: three times in all, in a row or not, means no
    # progress. A new compile error is answered without thinking; one that came back, or a wrong value,
    # with it.
    key="$(grep -m1 -E 'error: |^error|Exception|expected .*found' <<<"${problems:-$errors}" || head -1 <<<"${problems:-$errors}")"
    echo "   round $round: $(cut -c1-150 <<<"$key")"
    # What the code said there: the compiler prints it under the error.
    at="$(grep -m1 -F -A1 -- "$key" <<<"${problems:-$errors}" | sed -n '2{/note:/!s/^ *//p}' | cut -c1-160)"
    line="- round $round: $(cut -c1-220 <<<"$key")${at:+ — the code was: $at}"
    key="$(sed -E 's/:[0-9]+:[0-9]+:/:/' <<<"$key")"
    # A failed test always has the same first line: the values say whether something changed.
    [[ "$key" == *.test.* ]] && key+=" $(grep -i 'java' <<<"$errors" | cksum)"
    quick=""
    times=$(( ${seen["k$key"]:-0} + 1 )); seen["k$key"]=$times
    ((times == 1)) && [[ "$sampling" == '{}' && "$key" == *.zig:*"error: "* ]] && quick=1
    if ((times >= 3)); then
      { echo "### round $round: feedback"; echo "${problems}"; echo "${errors:-}"; } >>"$log"; break
    fi
    current="$(mktemp)"; fb="$(mktemp)"
    while read -r path; do
      [[ -f "$path" ]] && { echo "=== FILE: $path"; cat "$path"; echo "=== END"; }
    done <"$written" >"$current"
    cat "$appended"/* >>"$current" 2>/dev/null
    { echo "The checks failed. Fix the port, never the fixture data."; echo; echo "${problems}"; echo "${errors:-}"
      timeout 30 python3 tools/port-hints.py <<<"$problems"$'\n'"${errors:-}" 2>/dev/null
      if [[ -n "$past" ]]; then
        echo; echo "Your earlier attempts at this unit failed with these errors. Do not go back to any of those forms:"
        echo -n "$past"
        ((times > 1)) && echo "The current error had already come up before: patching it the same way does not work. Find a form that avoids all of them."
      fi; } >"$fb"
    past+="$line"$'\n'
    { echo "### round $round: feedback"; cat "$fb"; echo; } >>"$log"
    start_msgs
    add_msg "$msgs" assistant "$current"
    add_msg "$msgs" user "$fb"
    rm -f "$current" "$fb"
  done

  if [[ -n "$ok" ]]; then
    mark_verified "$unit"
    if green; then
      commit_unit "$unit" "$(zig build port -- show "$unit" 2>/dev/null | head -1)" -m "Ported-by: $model (local)"
      continue
    fi
    echo "   green, but not after marking the methods verified: $(first_failure | sed -n 2,4p)"
  fi
  echo "   not green after $((round > rounds ? rounds : round)) rounds; reset, left for Claude"
  reset_to "$start"
  give_up "$unit"
done
