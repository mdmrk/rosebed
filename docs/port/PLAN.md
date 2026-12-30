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
1. **Infrastructure and port: done.** Every method is `ported`, `verified`, `replaced` or `na` (`REPORT.md`).
2. **Cutover: done on 2026-12-25.** `src/app` runs `src/mc`; the legacy code is gone (local tag `codigo-antiguo`).
3. **Same behaviour: paused on 2026-12-27.** Whole sessions of both games compared, branch coverage of the
   original and a fuzzer, in place of the trace runner first planned. State, open items and how to resume: `SAME.md`.
4. **Performance: started on 2026-12-28.** Bit-identical results only: a change must leave every session's trace as it was.
   Done: chunk lookups (`ChunkMap.zig`) and lighting; on 2026-12-30, for debug builds,
   small functions made `inline`, `oop.virtual` without a second type check, chunks saved with `java.Deflater`,
   smooth lighting only for blocks that show a side, and a debug allocator that takes no stack traces.
