# rosebed

Minecraft b1.7.3 (client + dedicated server) in Zig 0.17 (`zig version` → 0.17.x).
**Mission: behaviour 100% identical to the original**, as idiomatic Zig. The function-by-function port is
finished; what is left is proving it the same and fixing what differs. That work is paused since 2026-12-27.

Start here:
1. `docs/port/SAME.md`: what is proved, what is left in order, and how to resume ("The loop").
2. `docs/port/PORTING.md`: translation rules, tracking, verification. Binding for any code in `src/mc` and `src/java`.
3. `docs/port/PLAN.md`: why, and the decisions taken. `docs/port/REPORT.md`: status by unit (generated).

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
../oracle/fixture.sh <Name>      # record fixtures from the real game (Java 8)
../oracle/play.sh piston mobs-1  # play whole scenes in the real game and record them
zig build play && ../oracle/compare.sh   # play them here too; prints the first difference
../oracle/game.sh survive-1 server-1   # play whole sessions of the real client and server (compare-game.sh)
tools/same-loop.sh               # Claude loop that hunts differences; its state is docs/port/SAME.md
tools/same-forever.sh            # the same, waiting out usage limits (started by ../rosebed-auto.sh)
../oracle/manifest.sh            # regenerate docs/port/manifest.tsv + classes.tsv
```

## Rules that bite
- The game is `src/mc` + `src/java`; `src/app` is only the platform (SDL3 window, input, sound and
  the two entry points). The pre-port code was deleted on 2026-12-25; the local tag
  `codigo-antiguo` still has it. It is not a reference for behaviour.
- Every ported function carries `/// java: Class.method(desc)`. `zig build port -- check` must
  pass before anything is committed.
- A failing parity test means the Zig is wrong. Never edit a fixture to make it pass.
- Keep bugs from b1.7.3. Deliberate differences go in `docs/port/DIVERGENCES.md`.
- **Always work and commit directly on `main`** (owner's decision, 2026-12-20): no feature
  branches and no PRs. One commit per unit, with the trailer `Ported: <unit>`.
- **Comments only when indispensable** (owner's rule, 2026-12-27), in Zig, Java and scripts alike: a trap that would
  make the next editor break something, or a b1.7.3 bug that looks like a mistake. Never what the code does, what
  the Java is called or who frees what by the usual conventions. `/// java:` markers are not comments: `check` needs them.
- Never add Claude as co-author: no `Co-Authored-By` trailer in any commit.
