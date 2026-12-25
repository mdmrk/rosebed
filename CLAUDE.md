# rosebed

Minecraft b1.7.3 (client + dedicated server) in Zig 0.17 (`zig version` → 0.17.x).
**Current mission: a function-by-function port of the decompiled game until the behaviour
is 100% identical**, as idiomatic Zig. Everything else is secondary.

Porting a unit (`/port-unit`, `tools/port-loop.sh`)? Its dossier `port/logs/<unit>.brief.md` and
`port/RULES.md` are all you need: skip the reading list below.

Otherwise start here, in this order:
1. `port/PLAN.md`: why, the decisions taken, the phases and the **Phase 0 checklist** (what is
   left before the autonomous loop can run).
2. `port/PORTING.md`: translation rules, tracking, verification, review checklist. Binding for
   any code in `src/mc` and `src/java`.
3. `port/REPORT.md`: current progress (`zig build port -- report` regenerates it).

The Java reference lives **outside this repo**, in `../build-artifacts/minecraft{,_server}/src`
(the decompiled game) and `../oracle` (fixture and manifest generators). See `../CLAUDE.md`.
Never copy decompiled Java into this repo, because it is public. Ids, markers and recorded
fixtures are fine.

## Commands
```sh
zig build -Doptimize=fast        # client + server into zig-out/bin (debug builds are slow to play)
zig build test                   # unit tests
zig build parity                 # parity tests vs fixtures recorded from the real game
zig build port -- check|report|next|show <unit>|mark …   # porting tracker
tools/port-local.sh              # loop on a local model (--llama: llama.cpp; --strata; default Ollama); failures go to Claude
tools/port-loop.sh               # Claude loop, one session per unit (sonnet; see the script header)
tools/port-brief.sh <unit>       # the dossier a porting session works from
../oracle/fixture.sh <Name>      # record fixtures from the real game (Java 8)
../oracle/play.sh piston mobs-1  # play whole scenes in the real game and record them
zig build play && ../oracle/compare.sh   # play them here too; prints the first difference
../oracle/game.sh survive-1 server-1   # play whole sessions of the real client and server (compare-game.sh)
tools/same-loop.sh               # Claude loop that hunts differences; its state is port/SAME.md
../oracle/manifest.sh            # regenerate port/manifest.tsv + classes.tsv
```

## Rules that bite
- The game is `src/mc` + `src/java`; `src/app` is only the platform (SDL3 window, input, sound and
  the two entry points). The pre-port code was deleted on 2026-12-25; the local tag
  `codigo-antiguo` still has it. It is not a reference for behaviour.
- Every ported function carries `/// java: Class.method(desc)`. `zig build port -- check` must
  pass before anything is committed.
- A failing parity test means the Zig is wrong. Never edit a fixture to make it pass.
- Keep bugs from b1.7.3. Deliberate differences go in `port/DIVERGENCES.md`.
- **Always work and commit directly on `main`** (owner's decision, 2026-12-20): no feature
  branches and no PRs. One commit per unit, with the trailer `Ported: <unit>`.
- Never add Claude as co-author: no `Co-Authored-By` trailer in any commit.
