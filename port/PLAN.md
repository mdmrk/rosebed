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
- [ ] `src/java`: `Random` (move `world/JavaRandom.zig`, fix `nextGaussian` via StrictMath),
      `int` (d2i, f2i, shifts, idiv/irem), `StrictMath` (fdlibm: sin cos tan asin acos atan
      atan2 exp log log10 pow sqrt cbrt…), `HashMap`/`HashSet` with Java 8 iteration order,
      `String.hashCode`, UTF-16 helpers. Each one gets a fixture in
      `../oracle/src/oracle/fixtures/client/Java*.java` (they test the JDK, which needs no game code)
- [ ] Make `zig build parity` green: it fails today on purpose (legacy `nextGaussian`,
      `abs_max` NaN, unchecked `sqrt_float`/`abs`/`bucketInt`). Retarget
      `test/parity/{JavaRandom,MathHelper}.zig` to `java.Random` and `mc.MathHelper` once they
      are ported. Until then `tools/port-loop.sh` cannot commit, because its green check
      includes parity
- [ ] `src/mc/` module skeleton + `side` build option + wiring in `build.zig` (tests, parity
      imports `mc`)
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
- [ ] CI: add `zig build parity` and `zig build port -- check` to `.github/workflows/ci.yml`
      (they need no Java)
- [ ] `port/DIVERGENCES.md`: rosebed extras and accepted differences

### Phase 1: bottom-up port (the autonomous loop)
Units in `units.tsv` order, layer by layer: base → registry → blocks → items → worldgen →
storage → world → entities → player → net → server → client → render. Each unit goes through
the workflow in PORTING.md §6. Driver: `tools/port-loop.sh` (one fresh Claude session per
unit; see that file). Then `next --verify` passes add fixtures and traces to `ported` units.

### Phase 2: cutover, one vertical slice at a time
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
