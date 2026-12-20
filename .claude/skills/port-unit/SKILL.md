---
name: port-unit
description: Port one work unit of Minecraft b1.7.3 Java (port/units.tsv) to idiomatic, bit-faithful Zig in src/mc, with markers, fixtures and status updates. Use when asked to port a unit/class, or by tools/port-loop.sh as "/port-unit <unit>".
---

# Port one unit

Argument: a unit name from `port/units.tsv`. If none is given, take `zig build port -- next`.

You are one step of a long autonomous port. Your job is narrow: port **this unit**
faithfully, prove what you can, and leave the tree green. Read `port/PORTING.md` first,
every time. It is the law here. Then:

1. **Worklist.** Run `zig build port -- show <unit>`. It lists every method, its Java line, its
   size, whether client and server differ, its overrides and overriders, and any existing
   markers.
2. **Read the Java.** Read the whole file for each class (`../build-artifacts/minecraft/src/...`;
   for `cs` classes with `client==server:NO` methods, also the `minecraft_server/src` file at
   `server_line`). Read the Zig of the direct superclasses already in `src/mc`. Do not port
   from memory or from legacy rosebed code. Legacy code may show how rosebed consumes a
   feature, never how it behaves.
3. **Write the Zig** in `src/mc/<layer>/<Class>.zig` (layout in PORTING.md §2). Every Java
   method becomes one Zig function with `/// java: <id>`, the statements in the same order,
   and numerics per PORTING.md §3.4. Inheritance and virtual calls use `src/java/oop.zig`.
   Dependencies in later units become minimal stubs with `// TODO(port: <unit>)` and **no
   marker**. Small ones may move into this unit instead: edit `port/units.tsv`.
4. **Fixtures.** For every method that is a function of its inputs (or of a small object you
   can build in Java), write `../oracle/src/oracle/fixtures/client/<Class>.java` (see
   `MathHelper.java` there), run `../oracle/fixture.sh <Class>` and write
   `test/parity/<Class>.zig` using `fixture.Coverage`, so every recorded method is checked.
   Register it in `test/parity/root.zig`.
5. **Green.** `zig build`, `zig build test`, `zig build parity`, `zig build port -- check` must
   all pass. Fix the port, never the fixture. If parity fails, the Zig is wrong.
6. **Status.** `zig build port -- mark <unit> ported`. Then, for methods covered by a passing
   fixture, `zig build port -- mark '<id or Class>' verified --evidence fixture:<Class>`
   (marking a whole class is fine when the fixture covers it all). Leave methods that are
   genuinely `na`/`replaced` with a note. Run `zig build port -- report`.
7. **Do not commit.** The loop runs `/port-review` in a fresh context, then commits.

If something is impossible right now (it needs the trace oracle, an unported class far
ahead, or a design decision), port what is sound, and mark the rest
`zig build port -- mark '<id>' blocked "<concrete reason>"`. Finish with a short summary:
what was ported, what was verified and how, what is blocked and why, and any rule in
PORTING.md that was unclear (so a person can sharpen it).
