#!/usr/bin/env bash
# Porting loop on a local model (Ollama, or any OpenAI-compatible server such as llama.cpp or Strata). Same gate as tools/port-loop.sh: the port is
# committed only when build, tests, parity and `port -- check` pass. A unit the model cannot
# get green in --rounds attempts is reset and listed in port/logs/local-failed.txt, which
# tools/port-loop.sh (Claude) then picks up: run it with --skip "" as usual, these units are
# still todo.
#
#   tools/port-local.sh [--max N] [--until-layer NN] [--max-lines L] [--rounds R]
#                       [--model M] [--ctx TOKENS] [--host URL] [--strata [PRESET]]
#
#   --max-lines L  leave units with more Java lines than L to Claude (default 400)
#   --rounds R     attempts per unit, each one fed the previous errors (default 4)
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

max=100000; until=""; max_lines=400; rounds=4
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

# The checks run code the model wrote: cap their memory and time, and keep the CPU load low
# while the model server holds the GPU.
guard=(systemd-run --user --scope -q -p MemoryMax=12G -p MemorySwapMax=0 nice -n 10 timeout -k 10 900)
jobs=(-j2)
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

Registration in `src/mc/root.zig` and `test/parity/root.zig` is done for you. Every Java method
in the method list needs its `/// java: <id>` marker with the exact id shown there. When you
get errors back, answer with the corrected complete files (only the ones that change).
EOF

skip_list() { paste -sd, "$failed_file"; }

register() { # zig file under src/mc
  local f="$1" name rel
  name="$(basename "$f" .zig)"; rel="${f#src/mc/}"
  grep -q "@import(\"$rel\")" src/mc/root.zig && return
  awk -v line="pub const $name = @import(\"$rel\");" '
    !done && /^pub const [A-Z][A-Za-z0-9_]* = @import\("/ { block = 1
      if (tolower($3) > tolower(substr(line, 11, index(line, " =") - 11))) { print line; done = 1 } }
    !done && block && !/^pub const [A-Z]/ { print line; done = 1 }
    { print }' src/mc/root.zig >src/mc/root.zig.new && mv src/mc/root.zig.new src/mc/root.zig
}

register_test() { # zig file under test/parity
  local name; name="$(basename "$1")"
  grep -q "@import(\"$name\")" test/parity/root.zig && return
  awk -v line="    _ = @import(\"$name\");" '
    !done && /^    _ = @import\("/ { block = 1; if ($0 > line) { print line; done = 1 } }
    !done && block && /^}/ { print line; done = 1 }
    { print }' test/parity/root.zig >test/parity/root.zig.new && mv test/parity/root.zig.new test/parity/root.zig
}

apply_reply() { # reply-file → writes files, prints problems; sets fixtures=() and zigs=()
  local out; out="$(mktemp -d)"
  awk -v dir="$out" '
    /^=== FILE: / { path = substr($0, 11); gsub(/[ \t\r]+$/, "", path); n++; f = dir "/" n
      print path > (dir "/" n ".path"); close(dir "/" n ".path"); printf "" > f; next }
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
      src/mc/*.zig|test/parity/*.zig) ;;
      ../oracle/src/oracle/fixtures/client/*.java) ;;
      *) echo "$path: not an allowed path"; continue ;;
    esac
    [[ "${path#../oracle/}" == *..* ]] && { echo "$path: not allowed"; continue; }
    mkdir -p "$(dirname "$path")"; cp "$body" "$path"
    grep -qxF "$path" "$written" || echo "$path" >>"$written"
    case "$path" in
      *.java) fixtures+=("$(basename "$path" .java)") ;;
      src/mc/*) zigs+=("$path"); register "$path" ;;
      test/parity/*) zigs+=("$path"); register_test "$path" ;;
    esac
  done
  rm -rf "$out"
  ((${#zigs[@]})) && zig fmt "${zigs[@]}" 2>&1 | grep -v "^src/\|^test/" | head -20
  local fx
  for fx in "${fixtures[@]}"; do
    "${guard[@]}" ../oracle/fixture.sh "$fx" >/tmp/port-local-fixture.$$ 2>&1 || { echo "../oracle/fixture.sh $fx failed:"; head -40 /tmp/port-local-fixture.$$; }
  done
  rm -f /tmp/port-local-fixture.$$
  return 0
}

ask() { # messages-file reply-file
  if [[ "$api" == openai ]]; then
    jq -n --arg model "$model" --argjson sampling "$sampling" --slurpfile msgs "$1" \
      '{model: $model, messages: $msgs[0], stream: false, max_tokens: 32768} + $sampling' |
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

mark_verified() { # unit: verified only where a passing fixture records the method by name
  local cls id name tsv
  while IFS=$'\t' read -r id cls name; do
    for tsv in test/parity/fixtures/"$cls".tsv test/parity/fixtures/"$cls".server.tsv; do
      [[ -f "$tsv" ]] || continue
      if cut -f1 "$tsv" | grep -qxF -e "$name" -e "$cls.$name"; then
        zig build port -- mark "$id" verified --evidence "parity:$cls" >/dev/null 2>&1; break
      fi
    done
  done < <(zig build port -- show "$1" 2>/dev/null | awk '/^== /{c=$2} /^  \[/{id=$NF; m=id; sub(/^[^.]*\./,"",m); sub(/\(.*/,"",m); print id "\t" c "\t" m}')
}

for ((n = 0; n < max; n++)); do
  require_clean
  skip="$(skip_list)"
  unit="$(zig build port -- next ${skip:+--skip "$skip"} 2>/dev/null)" || { echo "no units left"; break; }
  if [[ -n "$until" ]] && (( 10#$(layer_of "$unit") > 10#$until )); then
    echo "next unit $unit is past layer $until; stopping"; break
  fi
  lines="$(awk -F'\t' -v u="$unit" '$2 == u { print $3 }' port/units.tsv)"
  if (( lines > max_lines )); then
    echo "== $unit: $lines Java lines, left for Claude"; echo "$unit" >>"$failed_file"; continue
  fi

  start="$(git rev-parse HEAD)"
  log="port/logs/$unit.local.log"
  msgs="port/logs/$unit.local.json"
  echo "== $(date +%T) unit $unit ($lines Java lines) with $model"
  { tools/port-brief.sh "$unit" --examples; echo; echo "$format"; } >"port/logs/$unit.brief.md"
  written="port/logs/$unit.local.files"; : >"$written"; : >"$log"
  echo '[]' >"$msgs"
  add_msg "$msgs" user "port/logs/$unit.brief.md"

  # Each retry sends only the dossier, the files as they stand and the latest errors, so the
  # context (and the server's memory) stays bounded however many rounds it takes.
  ok=""
  for ((round = 1; round <= rounds; round++)); do
    reply="$(mktemp)"; errors=""
    trace "$unit round $round: asking the model"
    if ! ask "$msgs" "$reply" || [[ ! -s "$reply" ]]; then
      echo "   round $round: no answer from the model"; rm -f "$reply"; break
    fi
    { echo "### round $round: reply"; cat "$reply"; echo; } >>"$log"
    trace "$unit round $round: reply received"
    sleep 5
    trace "$unit round $round: applying files and recording fixtures"
    problems="$(apply_reply "$reply")"
    rm -f "$reply"
    zig build port -- mark "$unit" ported >/dev/null 2>&1
    if errors="$(first_failure)" && [[ -z "$problems" ]]; then ok=1; break; fi
    echo "   round $round: $(head -1 <<<"${problems:-$errors}" | cut -c1-120)"
    current="$(mktemp)"; fb="$(mktemp)"
    while read -r path; do
      [[ -f "$path" ]] && { echo "=== FILE: $path"; cat "$path"; echo "=== END"; }
    done <"$written" >"$current"
    { echo "The checks failed. Fix the port, never the fixture data."; echo; echo "${problems}"; echo "${errors:-}"; } >"$fb"
    { echo "### round $round: feedback"; cat "$fb"; echo; } >>"$log"
    echo '[]' >"$msgs"
    add_msg "$msgs" user "port/logs/$unit.brief.md"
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
  fi
  echo "   not green after $rounds rounds; reset, left for Claude"
  reset_to "$start"
  echo "$unit" >>"$failed_file"
done
