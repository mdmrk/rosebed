# Porting rules, short form

The one page every porting session reads. `port/PORTING.md` is the long form; open it only
when this page does not settle a question.

## Translation
- One Java method → one Zig function, statements in the same order, same evaluation order,
  same short-circuiting. Put `/// java: Class.method(desc)` right above it; the exact ids are
  in the dossier's method list. Keep b1.7.3 bugs. Never port from legacy rosebed code
  (`src/game`, `src/world`, …), only from the Java.
- File: `src/mc/<folder>/<Class>.zig`, one class per file, `const Class = @This();`. Fields
  snake_case, functions camelCase, Java names otherwise (MCP names; an unnamed `func_123_a`
  gets a descriptive name, the marker keeps the id).
- Imports: `std`, blank line, modules (`java`, …), blank line, relative files. No comments
  except `/// java:` markers and a `//` line for a non-obvious why. Run `zig fmt`.
- Constructors: `<init>` → `pub fn init(...) Class` (or `!*Class` with an allocator when the
  object has identity). Overloads get distinct names (`initCopy`, `squareDistanceToPoint`).
- Static fields: mutable → `pub var`; constant tables → `const` (comptime if pure).
- Interfaces: fat pointer `ptr` + `*const VTable` (see `src/mc/util/IProgressUpdate.zig`).
  Class inheritance and virtual calls: `src/java/oop.zig` (`virtual`, `super`, `cast`,
  `instanceOf`); read the example at the top of PORTING.md §3.3 if the unit has subclasses.
- A dependency that is not ported yet: write the smallest stub you need in the dependent file
  with `// TODO(port: <unit>)` and no marker.

## Numbers (the usual source of silent divergence)
- `int` i32, `long` i64, `short` i16, `byte` i8, `char` u16, `float` f32, `double` f64.
  Never widen or narrow on your own. `float` arithmetic stays f32; a mixed expression is f64
  exactly where Java promotes.
- Integer `+ - *` wrap: `+%`, `-%`, `*%`. Division and remainder: `java.int.idiv/irem/ldiv/lrem`
  (truncate, MIN/-1 safe). Shifts: `java.int.ishl/ishr/iushr/lshl/lshr/lushr` (count masked).
- Casts: `(int)f` → `java.int.f2i`/`d2i` (saturating, NaN → 0); `(byte)` `(short)` `(char)` →
  `@truncate`/`java.int.i2b` etc.; int → float is `@floatFromInt`.
- **Bitwise precedence differs.** In Zig `&`, `^`, `|` share one level, so always parenthesise
  them the way Java groups them (`(a & 240) | (b & 15)`).
- `Math.*` → `java.Math` (HotSpot semantics), `StrictMath.*` → `java.StrictMath`, never `std.math`
  for sin/cos/pow/log. `java.util.Random` → `java.Random`. `String.hashCode` → `java.string`.
- Float literals keep their Java type: `1.0E-7F` used in a double context is
  `@as(f64, @as(f32, 1.0e-7))`.
- Constant expressions: bare literals are `comptime_float` (128 bits), so `0.5 * (@sqrt(3.0) - 1.0)`
  rounds once and Java rounds every step. Type them: `@sqrt(@as(f64, 3.0))`.

## Proof
- For every method that is a function of its inputs (or of a small object you can build),
  write a fixture generator `../oracle/src/oracle/fixtures/client/<Class>.java` (implements
  `oracle.Fixture`, writes records with `oracle.Out`; copy the shape of `NibbleArray.java`),
  record it with `../oracle/fixture.sh <Class>`, and check it in `test/parity/<Class>.zig` with
  `fixture.iter` + `fixture.Coverage` (copy the shape of `test/parity/NibbleArray.zig`).
  Cover edges: negatives, zero, -0.0, NaN, overflow, bounds.
- A failing parity test means the Zig is wrong. Never edit a fixture to pass.
- Green means: `zig build`, `zig build test`, `zig build parity`, `zig build port -- check`.
- Status: `zig build port -- mark <unit> ported`, then
  `zig build port -- mark '<Class or id>' verified --evidence parity:<Fixture>` for what a
  passing fixture covers, `na`/`replaced` with a note where that is the truth, and
  `blocked "<concrete reason>"` for what cannot be done yet.

## Self-review before finishing (method by method)
Order of statements · f32 vs f64 · casts · wrapping · division/shift helpers · bitwise
parentheses · RNG calls (which instance, which method, bound, order) · virtual vs direct calls
(does the method have overriders?) · loop bounds and mutation while iterating · client/server
variants (`client==server:NO`) · every method has a marker or a status · no TODO hides
behaviour.
