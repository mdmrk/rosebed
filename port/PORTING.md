# Porting rules

Rosebed's goal is **behaviour identical to Minecraft b1.7.3**, written as idiomatic Zig.
The only source of truth is the decompiled game in `../build-artifacts` (see `../CLAUDE.md`).
Rosebed's pre-port code looks right but was written by eye. It is not a reference, so never
copy its behaviour without checking the Java.

This file defines how Java becomes Zig and how progress is tracked. `PLAN.md` has the phases
and the decisions behind them. `REPORT.md` shows where we are (it is generated).

---

## 1. Tracking

| file | who writes it | what |
|---|---|---|
| `port/manifest.tsv` | `../oracle/manifest.sh` | every Java method (5504): id, side, client==server, overrides, line, size, server name |
| `port/classes.tsv` | `../oracle/manifest.sh` | every Java class (720): side, super, file, dependencies |
| `port/units.tsv` | hand | work units in porting order (layer, unit, classes). Regroup freely; each class in exactly one unit |
| `port/status.tsv` | `zig build port -- mark` | status of each method that is not `todo` |
| `port/REPORT.md` | `zig build port -- report` | progress by layer and unit |

Never edit the generated files by hand. If the decompiled source changes, rerun
`../oracle/manifest.sh`.

### Method ids
`Class.method(desc)`, with project classes shortened in the descriptor:
`EntityLiving.attackEntityFrom(LEntity;I)Z`, `World.<init>(LISaveHandler;Ljava/lang/String;J)V`,
`Block.<clinit>()V` (static initialiser).

Client and server were deobfuscated separately, so the same method can have different names
on each side (`renderAsNormalBlock` / `isACube`, `func_806_a` / `func_647_a`). The manifest
unifies them under the **client** name. `server_name` and `server_line` tell you where to look
in `minecraft_server/src`.

### Markers
Every Zig function that ports a Java method carries a doc comment with its id:

```zig
/// java: EntityZombie.onLivingUpdate()V
pub fn onLivingUpdate(self: *EntityZombie, ...) void {
```

- You may leave out the descriptor when the name is unique in the class
  (`/// java: EntityZombie.onLivingUpdate`). `check` will tell you when it is not.
- Anything after the id is a free-form note: `/// java: World.tick()V (server variant)`.
- One Java method maps to one Zig function. Two markers for the same id are only allowed for
  real client and server variants.
- If a Java method was inlined into another function, put its marker on that function with a
  note, `/// java: Block.setLightValue(F)LBlock; (inlined into the block table)`, and mark it
  `replaced` or `ported` as appropriate.

### Statuses
| status | meaning | needs a marker |
|---|---|---|
| `todo` | not ported (the default when no row exists) | no |
| `ported` | translated 1:1 following these rules, compiles, reviewed against the Java | yes |
| `verified` | `ported` plus evidence that it behaves like the JVM. `evidence` says what: `fixture:<file>`, `trace:<scenario>`, `scenario:<name>`, `worldgen` | yes |
| `replaced` | the behaviour lives in rosebed-specific code (GL renderer, SDL input, audio). The marker sits on the replacement; the note explains the difference | yes |
| `na` | not ported at all, with the reason in the note (JSON library, applet, Swing console, …) | no (forbidden) |
| `blocked` | tried and stuck; the note says why. The loop skips it; a person or an interactive session resolves it | no |

`zig build port -- check` enforces all of this: markers point to real methods,
`ported`/`verified`/`replaced` have markers, methods with markers are not left as `todo`,
and `na`/`blocked` have reasons. It must pass after every unit.

### Commands
```sh
zig build port -- next                 # next unit to port
zig build port -- next --verify        # next ported unit still missing evidence
zig build port -- show <unit|Class>    # worklist: methods, Java lines, overrides, markers
zig build port -- mark <key> <status> [--evidence e] [note...]
                                       # key: id | Class.method | Class | Prefix* | unit
zig build port -- check
zig build port -- report
zig build parity [-Dparity-filter=Name]   # parity tests (fixtures from the real game)
../oracle/fixture.sh [--server] <Name>|all  # regenerate fixtures (needs Java 8 + build-artifacts)
../oracle/manifest.sh                       # regenerate manifest.tsv / classes.tsv
```

---

## 2. Code layout

```
src/java/      Java semantics, checked against the JVM (oop, Random, int, StrictMath, HashMap order…)
src/mc/        the port: one file per Java class, named after the class
  util/        MathHelper, Vec3D, AxisAlignedBB, NBT*, NibbleArray, MCHash, coords…   (layer 01)
  block/       Material, Block, Block*, TileEntity*, RailLogic…                         (02–03)
  item/        Item, ItemStack, Item*                                                   (02, 04)
  gen/         Noise*, MapGen*, WorldGen*, BiomeGen*, ChunkProvider{Generate,Hell,Sky}  (05)
  storage/     Chunk, RegionFile, ChunkLoader, SaveHandler, WorldInfo, MapData…         (06)
  world/       World, WorldProvider*, Explosion, Teleporter, SpawnerAnimals             (07)
  entity/      Entity, EntityLiving, mobs, projectiles, pathfinding                     (08)
  player/      EntityPlayer, inventories, containers, crafting, stats                   (09)
  net/         Packet*, NetHandler, NetworkManager                                      (10)
  server/      MinecraftServer, WorldServer, EntityTracker, NetServerHandler…           (11)
  client/      Minecraft (logic), WorldClient, PlayerController*, NetClientHandler, Gui* logic (12)
  render/      RenderBlocks geometry, models, particles, EntityRenderer maths…          (13)
src/<legacy>   pre-port rosebed modules (game, world, render, client, server, …): consumers
               of `mc`, retired subsystem by subsystem (PLAN.md, phase 3 "cutover")
test/parity/   parity tests + fixtures/ (recorded from the real game, committed)
test/scenario/ deterministic multi-tick scenarios compared by trace (phase 0 work)
tools/port.zig the tracker
```

The `mc` module is compiled once per binary with a comptime `side` option (`client` for
`rosebed`, `server` for `rosebed-server`). b1.7.3 single player runs the client code, not an
integrated server, so the client binary only ever needs the client side.

---

## 3. Translation rules

### 3.1 Faithfulness comes first
- **Port bugs too.** Off-by-ones, odd constants, the `+ 0.5` that "looks wrong": keep them.
  A comment `// b1.7.3 quirk: …` is welcome. Fixing them is a later and explicit decision,
  recorded in `DIVERGENCES.md`.
- **Same order of side effects.** The order of RNG calls, block updates, entity-list
  mutations and packet sends is behaviour. Never reorder, hoist or deduplicate them.
- **Same evaluation order** of operands and arguments when they have side effects (Java
  evaluates left to right). Split them into locals in the same order.
- **No "improvements".** No caching, no early-outs, no float→int changes, no merging of
  similar code unless the result is bit-identical. Speed comes later, with parity tests as
  the safety net.
- **Where client and server differ** (`client==server:NO` in `show`), port both and pick at
  comptime with `side`. Otherwise port once.

### 3.2 Style and naming (match the existing rosebed code)
- Code is almost comment-free. No `//!` file headers and no `///` doc comments, except the
  required `/// java:` markers. Explanations belong in `port/*.md`, not in the code.
- A `//` comment only explains a non-obvious *why*, usually a b1.7.3 quirk kept on purpose
  (`// Kept: vanilla multiplies by prevPosX here, so …`).
- File layout: `const std = @import("std");`, a blank line, module imports (`java`, `math`, …,
  alphabetical), a blank line, relative imports, then `const Class = @This();`, constants in
  snake_case, fields, functions.
- Use decl literals (`.init(...)`, `.empty`, `@splat(0)`).
- Test names are plain-language sentences about behaviour:
  `test "a zombie in daylight catches fire unless it stands in water"`.
- `zig fmt` clean.

Naming:
- Types and files: the Java class name (`EntityZombie.zig`, `const EntityZombie = @This();`).
- Methods keep the MCP name (it is already camelCase). Rename `func_1234_a`-style names to
  something descriptive; the marker keeps the link.
- Fields in snake_case: `motionX` → `motion_x`, `field_9077_F` → descriptive name plus
  `// java: field_9077_F`.
- Overloads (same name, different descriptor) get distinct names: `dropItem(int,int)` →
  `dropItem`, `dropItem(ItemStack)` → `dropItemStack`. Use the same names throughout the
  hierarchy so overrides keep matching.
- Constants and enums: a Java `int` constant set may become a Zig `enum(i32)` only if every
  use is covered and the numeric value never leaks. Ids written to disk or the network stay
  integers.

### 3.3 Classes and inheritance (`src/java/oop.zig`)
- A subclass embeds its superclass as `base: Super` and declares `pub const Base = Super;`.
- The root of each hierarchy (Entity, Block, Item, TileEntity, Packet, Container, Gui…) has
  `kind: Kind`, an enum of the **concrete** classes, with `Kind.Type()`.
- A method declared with an ancestor's name **is an override**, exactly as in Java. Virtual
  calls go through `oop.virtual(StaticType, "name", obj, .{args})`, super calls through
  `oop.super(Self, "name", self, .{args})`, and casts through `oop.cast` and `oop.instanceOf`.
  Do not write vtables by hand and do not use function-pointer fields as overrides.
  ```zig
  oop.virtual(Entity, "onUpdate", entity, .{});          // this.onUpdate()
  oop.super(EntityZombie, "onLivingUpdate", self, .{});   // super.onLivingUpdate()
  const zombie = oop.cast(EntityZombie, entity);          // (EntityZombie) entity
  if (oop.instanceOf(EntityMob, entity)) {}               // entity instanceof EntityMob
  ``` (Legacy
  rosebed does this, e.g. `Animal.Spec`; that is one source of today's discrepancies.)
- A Java call that is not virtual (static, private, or `final` with no override) is a plain
  Zig call.
- Interfaces (`IInventory`, `IBlockAccess`, `IWorldAccess`, `IChunkProvider`…) become
  fat-pointer interfaces (`ptr` + `*const VTable`, like `std.mem.Allocator`), built at
  comptime from the implementing type with `oop.Declaring`.
- Abstract methods: declare them on the abstract class as `@compileError` stubs, or give no
  default so a missing override fails to compile.

### 3.4 Numbers (where most silent divergences come from)
- `int` → `i32`, `long` → `i64`, `short` → `i16`, `byte` → `i8`, `char` → `u16`,
  `float` → `f32`, `double` → `f64`, `boolean` → `bool`. Never widen or narrow "because it is
  the same": `float` maths must stay `f32` and `double` maths `f64`. Respect Java's implicit
  promotions (`float * double` is computed in double; `int / int` is an int).
- **Integer overflow wraps in Java.** Use `+%`, `-%`, `*%` for `int`/`long` arithmetic unless
  the range is provably small (coordinates inside a chunk, loop counters). Seeds, hashes,
  RNG mixing and world coordinates times constants **always** wrap.
- Division `/` → `@divTrunc`, remainder `%` → `@rem` (sign follows the dividend). Never
  `@divFloor`/`@mod` unless the Java calls `MathHelper.bucketInt` or similar.
- Shifts: Java masks the count (`x << 33` == `x << 1` for int). `>>` → arithmetic shift,
  `>>>` → shift of the value bit-cast to unsigned. Use the `java.int` helpers.
- Casts: `(int)double`/`(int)float` saturate and map NaN to 0. **`@intFromFloat` is UB for
  those inputs**, so use `java.int.d2i`/`f2i`. `(byte)x`/`(short)x`/`(char)x` → `@truncate`
  + `@bitCast`. `(float)double` → `@floatCast` (round to nearest, as in Java).
- `Math.floor/ceil/abs/min/max`: Java `Math.max(a, b)` with NaN returns NaN, while `@max`
  ignores the NaN (the parity suite caught this in `MathHelper.abs_max`). Translate the
  expression as written (`a > b ? a : b`), not as an equivalent builtin.
- `Math.sin/cos/tan/atan/atan2/log/exp/pow`: use `java.StrictMath`, an fdlibm port checked
  against the JVM. Zig's `@sin`/`@log` differ in the last ulp (caught in `Random.nextGaussian`).
  `Math.sqrt` → `@sqrt` (both are correctly rounded).
- **Operator precedence differs.** In Zig `&`, `^` and `|` share one level and associate left
  (`a & b | c & d` is `((a & b) | c) & d`), and they bind tighter than `==`. In Java `&` > `^` > `|`,
  all below `==`. Always parenthesise bitwise expressions as Java groups them.
- Never use `@setFloatMode(.optimized)` in `mc/`.
- What `java.Math` reproduces (the reference JVM is HotSpot 8 on x86_64, measured with fixtures):
  `sin`/`cos` use x87 `fsin`/`fcos` for |x| <= pi/4 (80-bit result rounded to double) and
  fdlibm beyond that. `log` is `fldln2; fyl2x`, i.e. ln2·log2(x) rounded to 80 bits.
  `pow(x, 2.0)` is `x*x`. Otherwise `pow` is `fyl2x`, `frndint`, `f2xm1`, `fscale` at 64-bit
  precision, falling back to fdlibm whenever that path yields NaN (x <= 0 with non-integer
  y, the exponent out of range, infinities). `atan`/`atan2` are fdlibm. `round` is the JDK 8
  bit-twiddling version. `StrictMath` is fdlibm 5.3. The x87 steps are emulated in f128 and
  rounded to f80 wherever the FPU rounds.

### 3.5 Control flow and errors
- Exceptions the original **catches** are behaviour (corrupt chunk → regenerate, NBT read
  failure, `NumberFormatException` in commands). Model them as error unions in the same
  places, catching where the Java catches.
- Exceptions the original never catches (NPE, `ArrayIndexOutOfBounds`) crash the JVM. In Zig
  they are `unreachable`/safety panics. Do not invent recovery paths.
- `switch` fall-through, labelled `break`/`continue`, `do/while` and short-circuit evaluation
  must keep exactly the same flow.

### 3.6 Collections and order
- `ArrayList` → `std.ArrayList`, keeping Java's index semantics, including
  `remove(int)` shifting elements and removing while iterating by index (`--i`).
- **`HashMap`/`HashSet` iteration order is behaviour** whenever the code iterates them
  (EntityTracker, scheduled ticks, chunk unloading…). Use `java.HashMap`/`java.HashSet`, which
  reproduce Java 8's bucket order. Where the Java keys have identity hash codes the order was
  already random, so any order is faithful; say so in a comment.
- `TreeSet`/`TreeMap` → a sorted structure with the same comparator (`NextTickListEntry`).
- `MCHash`/`PlayerHash` are the game's own hash tables: port them literally (their iteration
  order matters).
- `java.util.Random` → `java.Random`. A Java `new Random()` with no seed becomes a seed
  injected by the caller, so tests and traces can make it deterministic.

### 3.7 Objects, memory and statics
- Java objects that are passed and mutated by reference stay pointers. Small immutable value
  objects (`Vec3D`, `AxisAlignedBB`, `ChunkCoordinates` once created) may become value types,
  **unless** the Java mutates a shared instance. Watch `Vec3D.createVector` and
  `AxisAlignedBB.getBoundingBoxFromPool`: those pools return objects that are reset every tick
  and sometimes aliased.
  `Vec3D` is a value type (unit base-1), so `Vec3D.initialize()` is a no-op.
  `MovingObjectPosition.hitVec` holds a pooled vector in Java, but nothing mutates a
  MovingObjectPosition and every reader (EntityRenderer, the projectiles) uses `hitVec` in the
  same call as the ray trace, before the pool can be reset. A copy is therefore faithful
  (unit base-2). Re-check this if a new reader keeps a hit across ticks or frames.
- Java enums become Zig `enum`s declared inside their file (`pub const EnumArt = enum {…}`,
  re-exported from `mc/root.zig`), tags in snake_case and in ordinal order. Constructor
  arguments live in a `std.EnumArray` built by a private `init` that carries the `<init>`
  marker. `values()` is `std.enums.values`, and the compiler-generated `valueOf` is `na`.
- Ownership follows the Java lifetime: whoever removes the object from its last list frees it
  (e.g. `World` frees entities when they leave `loadedEntityList`).
- Mutable `static` fields → `pub var` in the class file (process-global, as in the JVM).
  `static final` tables → `const` or init-once data. **Static initialiser order matters**
  (`Block.<clinit>`, `Item.<clinit>`, `StatList`, `AchievementList` assign ids as they run):
  port `<clinit>` as an explicit `init()` that runs in the same order the JVM would.
- Strings: `[]const u8` UTF-8. Where Java measures `length()` in UTF-16 units (chat limit,
  sign text, `ChatAllowedCharacters`), use the `java` UTF-16 helpers.

### 3.8 Threads and platform
- Java threads that only shuttle data (network reader/writer threads, the downloaders) are
  `na`; their behaviour is ported in the class they drive (`NetworkManager`), using rosebed's
  IO loop.
- LWJGL, GL, OpenAL and AWT calls → `replaced` by rosebed's SDL3/GL/audio layers. The
  *maths* around them (tessellated vertices, UVs, colours, fog, light levels, timings) is
  behaviour and is ported 1:1 in `mc/render`.

---

## 4. Verification

Evidence, from weakest to strongest:

1. **Review** (always). A second pass, by a fresh agent, compares the Java and the Zig line
   by line against the checklist in §5. Its outcome is `ported`.
2. **Fixture** (`test/parity/<Class>.zig`). A generator in
   `../oracle/src/oracle/fixtures/{client,server}/<Class>.java` calls the real method on edge
   and seeded-random inputs, and the Zig test replays every record bit for bit. Required for
   every method that is a function of its inputs: maths, noise, AABB, NBT, packets
   (encode/decode), crafting matching, block shapes and metadata logic. `Coverage.finish()`
   makes the test fail if a fixture method goes unchecked.
3. **Trace** (phase 0 builds it). Both sides run a scenario with seeded RNGs and log every
   RNG call (with the calling method), block change and entity state per tick. The first
   divergence names the method. Required for stateful systems: world tick, entities and AI,
   fluids, redstone, pistons, lighting, the spawner, the server tick and the entity tracker.
4. **Scenario/system:** worldgen byte-compare per seed; save files read back by the real
   game; packet streams compared; the real b1.7.3 client connected to rosebed-server.

`verified` requires 2, 3 or 4. A fixture that cannot be written (for example, the method
needs a full World) is fine: say so in the note and rely on traces.

Fixtures are committed (they are data recorded from the game, not its code), so
`zig build parity` runs without Java. Keep each file under ~2 MB: hash large outputs
(`Out.hd`/`Out.hb` ↔ `expectHashDoubles`/`expectHashBytes`).

---

## 5. Review checklist (one pass per method)

- [ ] Every statement of the Java body is present, in the same order (count the branches)
- [ ] float vs double kept; casts and promotions as in Java; no `@intFromFloat` on raw input
- [ ] Wrapping ops where Java can overflow; `@divTrunc`/`@rem`; shift semantics
- [ ] Bitwise expressions parenthesised the way Java's precedence groups them
- [ ] RNG calls: same generator instance, same method, same order, same bounds
- [ ] Virtual calls go through `oop.virtual` (if the Java method can be overridden anywhere —
      `show` lists "overridden by"), super calls through `oop.super`
- [ ] Short-circuit `&&`/`||` and ternaries keep their evaluation order
- [ ] Loops: same bounds, same direction, same mutation-during-iteration behaviour
- [ ] Side-specific (`client==server:NO`) behaviour handled for both sides
- [ ] No behaviour borrowed from legacy rosebed code without matching it to the Java
- [ ] Marker present; `zig build port -- check` passes

---

## 6. Unit workflow (what the loop does each time)

1. `zig build port -- next` → unit `U`; `zig build port -- show U` → worklist.
2. Read the Java for every class in U (client file; also the server file for `cs` classes
   with `!=` methods), and its direct superclasses' Zig ports.
3. Write or rewrite `src/mc/<layer>/<Class>.zig`, one Zig function per Java method, with
   markers. Unported dependencies: if they are in a later unit, port the minimum stub with
   `// TODO(port: Unit)` and no marker, or pull that class into this unit when it is small.
4. Fixture generator (if applicable) → `../oracle/fixture.sh <Class>` → parity test.
5. `zig build`, `zig build test`, `zig build parity`, `zig build port -- check`.
6. Fresh-context review against §5 (the `port-review` step of the loop). Fix the findings.
7. `zig build port -- mark U ported` (or `verified --evidence fixture:<Class>`),
   `zig build port -- report`, then one commit: `port(U): …` with the trailer `Ported: U`.
8. If stuck: `zig build port -- mark <key> blocked "<why>"`, commit what is sound, move on.
