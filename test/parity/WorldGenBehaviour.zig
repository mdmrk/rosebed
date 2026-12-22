const std = @import("std");

const java = @import("java");
const oop = java.oop;
const mc = @import("mc");
const Block = mc.Block;
const World = mc.World;
const TileEntity = mc.TileEntity;

const Thunk = @import("BlockBehaviour.zig").Thunk;
const fixture = @import("fixture.zig");

const radius = 20;
const width = 2 * radius + 1;
const below = 20;
const height = 56;
const log_limit = 300;

const Scene = struct {
    type: []const u8,
    args: []const i32,
    mode: enum { ground, cave },
    holes: i32,
    fill: []const i32,
    top: []const i32,
    extra: []const i32,
};

fn scene(comptime T: []const u8, args: []const i32, mode: @FieldType(Scene, "mode"), holes: i32, fill: []const i32, top: []const i32, extra: []const i32) Scene {
    return .{ .type = T, .args = args, .mode = mode, .holes = holes, .fill = fill, .top = top, .extra = extra };
}

// The table of ../oracle's WorldGenBehaviour.java.
const scenes = [_]Scene{
    scene("WorldGenFire", &.{}, .ground, 30, &.{87}, &.{ 87, 87, 88 }, &.{87}),
    scene("WorldGenFlowers", &.{37}, .ground, 20, &.{3}, &.{ 2, 2, 3, 12 }, &.{18}),
    scene("WorldGenFlowers", &.{38}, .ground, 20, &.{3}, &.{ 2, 60 }, &.{18}),
    scene("WorldGenFlowers", &.{39}, .ground, 60, &.{1}, &.{ 1, 2, 3, 20 }, &.{1}),
    scene("WorldGenPumpkin", &.{}, .ground, 20, &.{3}, &.{ 2, 2, 3 }, &.{18}),
    scene("WorldGenCactus", &.{}, .ground, 10, &.{12}, &.{ 12, 12, 3 }, &.{81}),
    scene("WorldGenReed", &.{}, .ground, 10, &.{3}, &.{ 2, 9, 3, 9, 12 }, &.{83}),
    scene("WorldGenDeadBush", &.{32}, .ground, 20, &.{12}, &.{ 12, 12, 2 }, &.{18}),
    scene("WorldGenTallGrass", &.{ 31, 1 }, .ground, 30, &.{3}, &.{ 2, 2, 3 }, &.{18}),
    scene("WorldGenTallGrass", &.{ 31, 2 }, .ground, 30, &.{3}, &.{ 2, 12 }, &.{17}),
    scene("WorldGenMinable", &.{ 16, 16 }, .cave, 100, &.{ 1, 1, 1, 3 }, &.{1}, &.{ 0, 13 }),
    scene("WorldGenMinable", &.{ 56, 7 }, .cave, 100, &.{1}, &.{1}, &.{0}),
    scene("WorldGenMinable", &.{ 13, 32 }, .cave, 50, &.{1}, &.{1}, &.{ 0, 3 }),
    scene("WorldGenClay", &.{32}, .cave, 300, &.{ 12, 12, 3 }, &.{12}, &.{9}),
    scene("WorldGenLiquids", &.{8}, .cave, 120, &.{1}, &.{1}, &.{ 0, 0, 3 }),
    scene("WorldGenLiquids", &.{10}, .cave, 120, &.{1}, &.{1}, &.{ 0, 0, 3 }),
    scene("WorldGenGlowStone1", &.{}, .cave, 500, &.{87}, &.{87}, &.{0}),
    scene("WorldGenGlowStone2", &.{}, .cave, 500, &.{87}, &.{87}, &.{0}),
    scene("WorldGenHellLava", &.{10}, .cave, 120, &.{87}, &.{87}, &.{ 0, 0, 13 }),
    scene("WorldGenLakes", &.{9}, .ground, 5, &.{ 1, 3 }, &.{ 2, 3 }, &.{18}),
    scene("WorldGenLakes", &.{11}, .ground, 5, &.{ 1, 3 }, &.{ 2, 1 }, &.{17}),
    scene("WorldGenDungeons", &.{}, .cave, 1, &.{ 1, 3 }, &.{1}, &.{0}),
    scene("WorldGenTrees", &.{}, .ground, 1, &.{3}, &.{ 2, 2, 2, 3 }, &.{ 18, 17 }),
    scene("WorldGenForest", &.{}, .ground, 1, &.{3}, &.{ 2, 2, 2, 3 }, &.{ 18, 17 }),
    scene("WorldGenTaiga1", &.{}, .ground, 1, &.{3}, &.{ 2, 2, 2, 3 }, &.{ 18, 17 }),
    scene("WorldGenTaiga2", &.{}, .ground, 1, &.{3}, &.{ 2, 2, 2, 3 }, &.{ 18, 17 }),
    scene("WorldGenBigTree", &.{}, .ground, 2, &.{3}, &.{ 2, 2, 2, 3 }, &.{ 18, 1 }),
    scene("WorldGenDeadBush", &.{32}, .ground, 5, &.{12}, &.{12}, &.{18}),
};

fn pick(from: []const i32, s: *java.Random) i32 {
    return from[@intCast(s.nextIntBound(@intCast(from.len)))];
}

// Java's FakeWorld: the same world from the same seed, and the same log of the calls it gets.
const FakeWorld = struct {
    world: World,
    ox: i32,
    oy: i32,
    oz: i32,
    salt: i32,
    ids: [width * height * width]i32,
    metas: [width * height * width]i32,
    log: std.ArrayList(u8),
    tiles: std.AutoArrayHashMapUnmanaged(usize, *TileEntity),
    gpa: std.mem.Allocator,

    fn init(w: *FakeWorld, gpa: std.mem.Allocator, sc: Scene, seed: i64) void {
        var s: java.Random = .init(seed);
        w.world = .{ .rand = .init(seed + 1), .hooks = .{ .ptr = w, .vtable = &vtable } };
        w.gpa = gpa;
        w.log = .empty;
        w.tiles = .empty;
        w.world.hell_world = s.nextIntBound(2) == 0;
        w.ox = s.nextIntBound(200) - 100;
        w.oy = 24 + s.nextIntBound(60);
        w.oz = s.nextIntBound(200) - 100;
        w.salt = s.nextIntBound(1000);
        @memset(&w.ids, 0);
        @memset(&w.metas, 0);
        const rough = 1 + s.nextIntBound(3);
        for (0..width) |x| for (0..width) |z| {
            const ground = below - 1 - (if (s.nextIntBound(4) == 0) s.nextIntBound(rough) else 0);
            for (0..height) |y| {
                const id = &w.ids[(x * height + y) * width + z];
                const odd = s.nextIntBound(1000) < sc.holes;
                if (sc.mode == .cave) {
                    id.* = pick(if (odd) sc.extra else sc.fill, &s);
                } else if (y < ground) {
                    id.* = pick(sc.fill, &s);
                } else if (y == ground) {
                    id.* = pick(sc.top, &s);
                } else if (odd) id.* = pick(sc.extra, &s);
            }
        };
    }

    fn index(w: *const FakeWorld, x: i32, y: i32, z: i32) ?usize {
        const a = x -% w.ox +% radius;
        const b = y -% w.oy +% below;
        const c = z -% w.oz +% radius;
        if (a < 0 or b < 0 or c < 0 or a >= width or b >= height or c >= width) return null;
        return @intCast((a * height + b) * width + c);
    }

    pub fn from(p: *anyopaque) *FakeWorld {
        return @ptrCast(@alignCast(p));
    }

    // Java's log has the name of some calls only, and a mark while updates are immediate.
    pub fn record(w: *FakeWorld, name: []const u8, args: anytype) void {
        const eql = std.mem.eql;
        const shown = if (eql(u8, name, "playSoundEffect")) "sound" else if (eql(u8, name, "spawnParticle")) "particle" else name;
        w.print("{s}{s}(", .{ if (w.world.scheduled_updates_are_immediate) "!" else "", shown });
        var n: usize = 0;
        inline for (args) |arg| {
            const wanted = if (shown.ptr != name.ptr) @TypeOf(arg) == []const u8 else true;
            if (wanted) {
                if (n > 0) w.print(",", .{});
                n += 1;
                switch (@TypeOf(arg)) {
                    i32 => w.print("{d}", .{arg}),
                    []const u8 => w.print("{s}", .{arg}),
                    else => w.print("?", .{}),
                }
            }
        }
        w.print(") ", .{});
    }

    fn print(w: *FakeWorld, comptime fmt: []const u8, args: anytype) void {
        w.log.print(w.gpa, fmt, args) catch @panic("OOM");
    }

    fn noise(w: *const FakeWorld, x: i32, y: i32, z: i32, n: i32) i32 {
        return @mod(x *% 7 +% y *% 3 +% z *% 5 +% w.salt, n);
    }

    fn set(w: *FakeWorld, x: i32, y: i32, z: i32, id: ?i32, meta: i32) bool {
        const k = w.index(x, y, z) orelse return false;
        if (id) |n| w.ids[k] = n;
        w.metas[k] = @max(meta, 0);
        const tile: ?*TileEntity = if (id == 54)
            &(mc.TileEntityChest.init(w.gpa) catch @panic("OOM")).base
        else if (id == 52)
            &(mc.TileEntityMobSpawner.init(w.gpa) catch @panic("OOM")).base
        else
            null;
        if (tile) |t| w.tiles.put(w.gpa, k, t) catch @panic("OOM");
        return true;
    }

    const vtable: World.Hooks.VTable = blk: {
        @setEvalBranchQuota(10000);
        var v: World.Hooks.VTable = undefined;
        for (std.meta.fieldNames(World.Hooks.VTable)) |name| {
            const Fn = std.meta.Child(@FieldType(World.Hooks.VTable, name));
            @field(v, name) = &Thunk(FakeWorld, name, Fn).call;
        }
        break :blk v;
    };

    pub fn getBlockId(w: *FakeWorld, x: i32, y: i32, z: i32) i32 {
        return if (w.index(x, y, z)) |k| w.ids[k] else 0;
    }
    pub fn getBlockMetadata(w: *FakeWorld, x: i32, y: i32, z: i32) i32 {
        return if (w.index(x, y, z)) |k| w.metas[k] else 0;
    }
    pub fn getBlockTileEntity(w: *FakeWorld, x: i32, y: i32, z: i32) ?*TileEntity {
        return w.tiles.get(w.index(x, y, z) orelse return null);
    }
    pub fn setBlock(w: *FakeWorld, x: i32, y: i32, z: i32, id: i32) bool {
        return w.set(x, y, z, id, 0);
    }
    pub const setBlockWithNotify = setBlock;
    pub fn setBlockAndMetadata(w: *FakeWorld, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
        return w.set(x, y, z, id, meta);
    }
    pub const setBlockAndMetadataWithNotify = setBlockAndMetadata;
    pub fn setBlockMetadata(w: *FakeWorld, x: i32, y: i32, z: i32, meta: i32) bool {
        return w.set(x, y, z, null, meta);
    }
    pub fn setBlockMetadataWithNotify(w: *FakeWorld, x: i32, y: i32, z: i32, meta: i32) void {
        _ = w.set(x, y, z, null, meta);
    }
    pub fn getBlockLightValue(w: *FakeWorld, x: i32, y: i32, z: i32) i32 {
        return w.noise(x, y, z, 16);
    }
    pub fn getFullBlockLightValue(w: *FakeWorld, x: i32, y: i32, z: i32) i32 {
        return w.noise(x, y, z, 15);
    }
    pub fn getSavedLightValue(w: *FakeWorld, kind: mc.EnumSkyBlock, x: i32, y: i32, z: i32) i32 {
        return w.noise(x + @as(i32, @backingInt(kind)), y, z, 3);
    }
    pub fn canBlockSeeTheSky(w: *FakeWorld, x: i32, y: i32, z: i32) bool {
        return w.noise(x, y, z, 2) == 0;
    }
    pub fn checkChunksExist(_: *FakeWorld, _: i32, _: i32, _: i32, _: i32, _: i32, _: i32) bool {
        return true;
    }

    fn contents(w: *FakeWorld, out: *std.ArrayList(u8)) !void {
        const Sort = struct {
            keys: []const usize,
            pub fn lessThan(c: @This(), a: usize, b: usize) bool {
                return c.keys[a] < c.keys[b];
            }
        };
        w.tiles.sort(Sort{ .keys = w.tiles.keys() });
        for (w.tiles.keys(), w.tiles.values()) |k, tile| {
            try out.print(w.gpa, "{d}=", .{k});
            if (tile.kind == .mob_spawner) {
                try out.appendSlice(w.gpa, oop.cast(mc.TileEntityMobSpawner, tile).mob_id);
            } else {
                const chest = oop.cast(mc.TileEntityChest, tile);
                for (0..@intCast(chest.getSizeInventory())) |slot| {
                    const i = chest.getStackInSlot(@intCast(slot)) orelse continue;
                    try out.print(w.gpa, "{d}:{d}:{d}:{d},", .{ slot, i.item_id, i.stack_size, i.item_damage });
                }
            }
            try out.append(w.gpa, ' ');
        }
    }
};

/// The starting point, and for caves the space around it.
fn start(w: *FakeWorld, sc: Scene, s: *java.Random) [3]i32 {
    const x = w.ox;
    var y = w.oy;
    const z = w.oz;
    const is = struct {
        fn is(a: Scene, name: []const u8) bool {
            return std.mem.eql(u8, a.type, name);
        }
    }.is;
    if (sc.mode == .cave) {
        if (is(sc, "WorldGenDungeons")) {
            var c = s.nextIntBound(7);
            while (c > 0) : (c -= 1) {
                const side = s.nextIntBound(4);
                const off = s.nextIntBound(5) - 2;
                var t: i32 = 2;
                while (t < 7) : (t += 1) for (0..2) |up| {
                    const a = if (side < 2) off else if (side == 2) t else -t;
                    const b = if (side >= 2) off else if (side == 0) t else -t;
                    w.ids[w.index(x + a, y + @as(i32, @intCast(up)), z + b).?] = 0;
                };
            }
        }
        if (s.nextIntBound(5) != 0) {
            w.ids[w.index(x, y, z).?] = if (is(sc, "WorldGenClay")) 9 else if (s.nextIntBound(5) != 0) 0 else sc.fill[0];
            const around = [6][3]i32{ .{ 0, 1, 0 }, .{ 0, -1, 0 }, .{ -1, 0, 0 }, .{ 1, 0, 0 }, .{ 0, 0, -1 }, .{ 0, 0, 1 } };
            const open = 1 + s.nextIntBound(6);
            for (around, 0..) |d, f| w.ids[w.index(x + d[0], y + d[1], z + d[2]).?] = if (f == open) 0 else sc.fill[0];
        }
    } else if (is(sc, "WorldGenLakes")) {
        y += s.nextIntBound(6);
    } else if (s.nextIntBound(8) == 0) y += s.nextIntBound(3) - 1;
    return .{ x, y, z };
}

/// Makes the generator as Java's constructor call would and runs it.
fn run(comptime T: type, args: []const i32, scale: [3]f64, w: *FakeWorld, rand: *java.Random, at: [3]i32) bool {
    var g: T = undefined;
    switch (@typeInfo(@TypeOf(T.init)).@"fn".param_types.len) {
        1 => T.init(&g),
        2 => T.init(&g, args[0]),
        3 => T.init(&g, args[0], args[1]),
        else => @compileError(@typeName(T) ++ ".init takes self and the arguments of the Java constructor"),
    }
    oop.virtual(mc.WorldGenerator, "setGeneratorPosition", &g.base, .{ scale[0], scale[1], scale[2] });
    return oop.virtual(mc.WorldGenerator, "generate", &g.base, .{ &w.world, rand, at[0], at[1], at[2] });
}

const names = blk: {
    var list: []const []const u8 = &.{};
    next: for (scenes) |sc| {
        for (list) |n| if (std.mem.eql(u8, n, sc.type)) continue :next;
        list = list ++ .{sc.type};
    }
    break :blk list;
};

test "every ported WorldGen* generates what the real game's does" {
    const gpa = std.testing.allocator;
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();

    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    const w = try gpa.create(FakeWorld);
    defer gpa.destroy(w);
    var mismatches: u32 = 0;
    var it = fixture.iter(@embedFile("fixtures/WorldGenBehaviour.tsv"));
    while (it.next()) |rec| {
        const r = &rec;
        inline for (names) |name| if (@hasDecl(mc, name) and r.is(name)) {
            _ = arena.reset(.retain_capacity);
            const sc = scenes[@intCast(r.arg(i32, 0))];
            const seed = r.arg(i64, 1);
            w.init(arena.allocator(), sc, seed);
            var s: java.Random = .init(seed + 2);
            const at = start(w, sc, &s);
            try std.testing.expectEqual([3]i32{ r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4) }, at);
            // Java's Arrays.hashCode: a different scene would make every other difference meaningless.
            var scenery: i32 = 1;
            for (w.ids) |id| scenery = scenery *% 31 +% id;
            try std.testing.expectEqual(r.arg(i32, 8), scenery);
            var rand: java.Random = .init(seed + 3);
            const result = run(@field(mc, name), sc.args, .{ r.arg(f64, 5), r.arg(f64, 6), r.arg(f64, 7) }, w, &rand, at);

            const log = w.log.items;
            var hash: i32 = 0;
            for (log) |c| hash = hash *% 31 +% c;
            var tiles: std.ArrayList(u8) = .empty;
            try w.contents(&tiles);
            const same = r.ret(bool, 0) == result and r.ret(i32, 1) == log.len and r.ret(i32, 2) == hash and
                r.ret(i32, 4) == rand.nextInt() and r.ret(i32, 5) == w.world.rand.nextInt() and std.mem.eql(u8, r.ret([]const u8, 6), tiles.items);
            if (!same) {
                mismatches += 1;
                const java_log = r.ret([]const u8, 3);
                const zig_log = log[0..@min(log.len, log_limit)];
                const first = std.mem.findDiff(u8, java_log, zig_log) orelse java_log.len;
                const from = if (std.mem.findScalarLast(u8, java_log[0..@min(first, java_log.len)], ' ')) |k| k + 1 else 0;
                std.debug.print(
                    \\{s}({any}).generate at ({d},{d},{d}), fixture line {d}
                    \\  java: returned {}, {d} characters of world calls, from the first difference: {s}
                    \\  zig:  returned {}, {d} characters of world calls, from the first difference: {s}
                    \\  chests and spawners: java "{s}" zig "{s}"
                    \\
                , .{
                    name,                 sc.args,       at[0],            at[1],  at[2],   r.line,
                    r.ret(bool, 0),       r.ret(i32, 1), java_log[from..], result, log.len, zig_log[@min(from, zig_log.len)..],
                    r.ret([]const u8, 6), tiles.items,
                });
                if (mismatches >= 4) return error.ParityMismatch;
            }
        };
    }
    if (mismatches > 0) return error.ParityMismatch;
}
