# Port plan: rosebed → 100% b1.7.3 behaviour

Started 2026-12-20. Rules: `PORTING.md`. Progress: `REPORT.md` (`zig build port -- report`).

## Why

Rosebed looks and plays like b1.7.3, but it was written by eye rather than by translating the
code, so it diverges in many small ways that nobody can list. Before this plan, no line of Zig
pointed to the Java it implements. The fix is a function-by-function port of the decompiled
game, with three properties:

1. **Exact inventory.** The manifest lists every Java method (5504 in 720 classes, client and
   server merged), so "done" is measurable.
2. **1:1 traceability.** Every Zig function names its Java method (`/// java:` marker), and
   `zig build port -- check` cross-checks it all.
3. **Differential evidence.** The real game (Java 8, `../build-artifacts`) produces fixtures and
   traces, and the Zig port must match them bit for bit. Agents do not judge fidelity by eye.

## Decisions (2026-12-20, with the owner)

- **Single player follows the client jar, the dedicated server follows the server jar.** Each
  class is ported once; where client and server bodies differ (74 methods, `same=!=` in the
  manifest), both variants are ported and selected at comptime with `side`.
- **The decompiled source and the oracle stay out of the public repo.** They live in
  `../build-artifacts` and `../oracle`. Recorded fixtures *are* committed, so parity tests run
  in CI without Java.
- **Rewrite rather than patch.** The legacy layers (entities, world, game) do not follow the Java
  structure, so the port lives in `src/mc/` with the Java class structure. Legacy modules are
  deleted at cutover. Anything in the project may be refactored or removed.
- **The JVM reference is OpenJDK 8.** It is what we can run. HashMap iteration order and Math
  intrinsics follow it. Where Java 6 (2011) would have differed, Java 8 wins and the note goes
  in `DIVERGENCES.md`.
- **All work happens directly on `main`**: no branches or PRs, one commit per unit or task.
- Rosebed extras (commands, touch, gamepad, fullscreen, mipmaps, chat editing) stay, behind
  clear boundaries, and are listed in `DIVERGENCES.md`.

## Phases

### Phase 0: infrastructure (interactive sessions, before the loop)
- [x] Decompile with RetroMCP (`../build-artifacts/minecraft{,_server}/src`, recompiled `bin/`)
- [x] Manifest generator with client/server name unification (`../oracle/manifest.sh`)
- [x] Work units and layers (`units.tsv`), status table, tracker (`zig build port`)
- [x] Fixture oracle (`../oracle/fixture.sh`) + Zig harness (`test/parity`) + `zig build parity`.
      The first two fixtures already found real bugs: `Random.nextGaussian` (ulp, `@log` vs
      StrictMath) and `MathHelper.abs_max` (NaN)
- [x] `src/java/oop.zig`: comptime virtual dispatch / super / casts / instanceof
- [x] `src/java`: `Random` (replaces `world/JavaRandom.zig`; `nextGaussian` via StrictMath),
      `int`, `Math` (HotSpot 8 x86_64 intrinsics: x87 emulated in f128/f80), `StrictMath`
      (fdlibm sin cos log pow, plus atan atan2 sqrt), `string` (`hashCode`, UTF-16 length).
      Fixtures `Java{Int,Math,Random,String}` match bit for bit
- [x] `src/java`: `HashMap`/`HashSet` with Java 8 iteration order (treeified bins included)
      and `FloatingDecimal` (`Double.toString`/`Float.toString`). Fixtures `JavaHashMap` and
      `JavaFloating` match
- [ ] `src/java`: the remaining fdlibm functions (tan asin acos exp log10
      cbrt…) as the ported code first needs them
- [x] `zig build parity` green, `test/parity/MathHelper.zig` retargeted to `mc.MathHelper`
- [x] `src/mc/` skeleton: one module per side (`mc_options.side`), wired into `zig build test`
      and `parity` (client side). First unit, `base-1`, ported and verified by hand as the
      reference for the loop
### Remaining Phase 0 work, one fresh session each

Keep every session small: open a new `claude` session in `rosebed/`, paste the prompt, and let
it end with a commit on main. Tick the box here in that commit. Sessions A, B and F do not
depend on anything else; C needs B, D needs C, E needs D.

- [ ] **A. Worldgen comparator.** Prompt: "Phase 0 session A from port/PLAN.md: a fixture
      generator in ../oracle that dumps, for a few seeds and a small radius, the SHA-1 of each
      chunk's blocks/data/skylight/blocklight/heightmap from ChunkProviderGenerate (and Hell),
      plus a parity test skeleton that the 05-worldgen units will point at mc."
- [ ] **B. Determinism patch.** Prompt: "Phase 0 session B: ../oracle/patch.sh that rebuilds
      ../oracle/patched/ from build-artifacts with every new Random() and Math.random() routed
      through one seedable hook and currentTimeMillis/nanoTime fixed, so the same input gives
      the same run twice."
- [ ] **C. Java trace runner.** Prompt: "Phase 0 session C: a headless runner on the patched
      classes that creates a world from a seed, applies scripted actions, ticks N times and
      writes JSONL (RNG calls with caller, block changes, entity snapshots per tick)."
- [ ] **D. Zig trace hooks and tracediff.** Prompt: "Phase 0 session D: the same trace events
      emitted from src/mc (comptime-disabled in release) and tools/tracediff, which prints the
      first divergence with context."
- [ ] **E. Scenarios.** Prompt: "Phase 0 session E: test/scenario/<name>.json (seed, setup
      actions, ticks, what to dump) and `zig build scenario -- <name>` running both sides
      through tracediff."
- [x] **F. java collections and Double.toString.** Prompt: "Phase 0 session F: java.HashMap
      and java.HashSet with Java 8 iteration order, and Double.toString/Float.toString as JDK 8
      prints them, each with a fixture; then unblock Vec3D.toString."

The loop can already run layers 01–06 meanwhile (`tools/port-loop.sh --until-layer 06`).
Layers 07+ wait for E.

- [ ] **Trace oracle**: (a) a determinism patch for the Java side (seed every `new Random()` and
      `Math.random()` through one hook; fixed `System.currentTimeMillis` for the world tick);
      (b) a headless Java runner that loads or creates a world from a seed, applies scripted
      actions, ticks N times and writes JSONL (RNG calls with caller, block changes, entity
      snapshots per tick); (c) the same trace hooks in `mc` (comptime-disabled in release);
      (d) `tools/tracediff` that prints the first divergence with context. Patched Java lives in
      `../oracle/patched/` and is rebuilt from `build-artifacts` by a script, never edited by hand.
- [ ] Scenario format (`test/scenario/<name>.json`: seed, setup actions, ticks, which state to
      dump) + `zig build scenario -- <name>`
- [ ] Worldgen comparator: Java dumps the chunk byte arrays (blocks, meta, light, heightmap) for
      N seeds and radius R as hashes; a parity test compares them
- [x] CI: add `zig build parity` and `zig build port -- check` to `.github/workflows/ci.yml`
      (they need no Java)
- [x] `port/DIVERGENCES.md`: rosebed extras and accepted differences

### Phase 1: bottom-up port (the autonomous loop)
Units in `units.tsv` order, layer by layer: base → registry → blocks → items → worldgen →
storage → world → entities → player → net → server → client → render. Each unit goes through
the workflow in PORTING.md §6. Driver: `tools/port-loop.sh` (one fresh Claude session per
unit; see that file). Then `next --verify` passes add fixtures and traces to `ported` units.

### Phase 2: cutover, one vertical slice at a time
**Done on 2026-12-25** in one step: `src/app` runs `src/mc`, and the legacy code is gone. The plan was:

The game must build and run at every commit. Swap consumers to `mc`, then delete the legacy code:
1. worldgen + chunk + storage → the renderer and server read `mc` chunks
2. world tick, blocks, fluids, redstone, pistons, lighting
3. entities + AI + spawner
4. player, inventory, containers, crafting, stats
5. protocol + server (`rosebed-server` becomes `mc/server` + an IO shell)
6. client logic (PlayerController, NetClientHandler, GUI logic), then render semantics
After each slice, run the full parity/scenario suite and play-test. Delete legacy tests that
only asserted legacy behaviour.

### Phase 3: system parity and soak
Long seeded scenarios in nightly runs (mob farms, redstone, water/lava, TNT, nether portal,
multiplayer bot sessions). The real b1.7.3 client against rosebed-server, and the rosebed
client against the real server. Every divergence becomes a `blocked`/`todo` row or a fix.

### Phase 4: performance
Only now, with the parity suite as a safety net: optimise hot paths, and keep bit-identical
results.

## Risks and how they are handled
- **Cyclic dependencies** (World ↔ Entity ↔ Block): port in layer order with stubs marked
  `TODO(port: Unit)`, which are not `ported`. `check` keeps stubs honest, because markers only
  go on real ports.
- **Agent drift from the rules**: the reviewer pass uses a fresh context, `check` is mechanical,
  and parity is bitwise.
- **Long-running loop failures**: one commit per unit. The driver resets the worktree on
  failure and marks the unit `blocked` after two attempts.
- **Licensing**: no decompiled code in the repo. Markers and ids are names only; fixtures are
  recorded data.
