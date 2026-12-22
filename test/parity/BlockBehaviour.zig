const std = @import("std");

const java = @import("java");
const oop = java.oop;
const mc = @import("mc");
const AxisAlignedBB = mc.AxisAlignedBB;
const Block = mc.Block;
const World = mc.World;

const fixture = @import("fixture.zig");

const radius = 3;
const width = 2 * radius + 1;
const log_limit = 600;
const plain = [_]i32{ 4, 5, 7, 22, 45, 48 };
const support = [_]i32{ 1, 2, 3, 8, 9, 10, 11, 12, 51, 55, 60, 75, 76, 18, 79, 17 };

// Java's FakeWorld: the same world from the same seed, and the same log of the calls it gets.
const FakeWorld = struct {
    world: World,
    ox: i32,
    oy: i32,
    oz: i32,
    salt: i32,
    palette: [6]i32,
    ids: [width * width * width]i32 = @splat(0),
    metas: [width * width * width]i32 = @splat(0),
    log: std.ArrayList(u8) = .empty,
    gpa: std.mem.Allocator,

    fn init(w: *FakeWorld, gpa: std.mem.Allocator, self_id: i32, seed: i64) void {
        var s: java.Random = .init(seed);
        w.* = .{ .world = .{ .rand = .init(seed + 1) }, .gpa = gpa, .ox = undefined, .oy = undefined, .oz = undefined, .salt = undefined, .palette = undefined };
        w.ox = s.nextIntBound(200) - 100;
        w.oy = 20 + s.nextIntBound(80);
        w.oz = s.nextIntBound(200) - 100;
        w.salt = s.nextIntBound(1000);
        w.world.multiplayer_world = s.nextIntBound(8) == 0;
        const wide = s.nextIntBound(10) >= 6;
        w.palette[0] = 0;
        w.palette[1] = self_id;
        w.palette[2] = 4;
        w.palette[3] = plain[@intCast(s.nextIntBound(plain.len))];
        w.palette[4] = if (wide) support[@intCast(s.nextIntBound(support.len))] else 5;
        w.palette[5] = if (wide) 1 + s.nextIntBound(96) else self_id;
        const density = 1 + s.nextIntBound(5);
        for (&w.ids, &w.metas) |*id, *meta| {
            if (s.nextIntBound(6) < density) id.* = w.palette[@intCast(s.nextIntBound(w.palette.len))];
            if (id.* != 0) meta.* = s.nextIntBound(16);
        }
        const centre = w.index(w.ox, w.oy, w.oz).?;
        w.ids[centre] = self_id;
        w.metas[centre] = s.nextIntBound(16);
        w.world.hooks = .{ .ptr = w, .vtable = &vtable };
    }

    fn index(w: *const FakeWorld, x: i32, y: i32, z: i32) ?usize {
        const a = x - w.ox + radius;
        const b = y - w.oy + radius;
        const c = z - w.oz + radius;
        if (a < 0 or b < 0 or c < 0 or a >= width or b >= width or c >= width) return null;
        return @intCast((a * width + b) * width + c);
    }

    fn record(w: *FakeWorld, name: []const u8, args: anytype) void {
        w.print("{s}(", .{name});
        inline for (args, 0..) |arg, k| {
            if (k > 0) w.print(",", .{});
            writeValue(w.gpa, &w.log, arg);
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
        w.metas[k] = meta;
        return true;
    }

    const vtable: World.Hooks.VTable = blk: {
        var v: World.Hooks.VTable = undefined;
        for (std.meta.fieldNames(World.Hooks.VTable)) |name| {
            const Fn = std.meta.Child(@FieldType(World.Hooks.VTable, name));
            @field(v, name) = &Thunk(FakeWorld, name, Fn).call;
        }
        break :blk v;
    };

    fn from(p: *anyopaque) *FakeWorld {
        return @ptrCast(@alignCast(p));
    }

    pub fn getBlockId(w: *FakeWorld, x: i32, y: i32, z: i32) i32 {
        return if (w.index(x, y, z)) |k| w.ids[k] else 0;
    }
    pub fn getBlockMetadata(w: *FakeWorld, x: i32, y: i32, z: i32) i32 {
        return if (w.index(x, y, z)) |k| w.metas[k] else 0;
    }
    pub fn setBlock(w: *FakeWorld, x: i32, y: i32, z: i32, id: i32) bool {
        return w.set(x, y, z, id, 0);
    }
    pub const setBlockWithNotify = setBlock;
    pub fn setBlockAndMetadata(w: *FakeWorld, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
        return w.set(x, y, z, id, @max(meta, 0));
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
        return w.noise(x + @as(i32, @backingInt(kind)), y, z, 16);
    }
    pub fn canBlockSeeTheSky(w: *FakeWorld, x: i32, y: i32, z: i32) bool {
        return w.noise(x, y, z, 2) == 0;
    }
    pub fn canBlockBeRainedOn(w: *FakeWorld, x: i32, y: i32, z: i32) bool {
        return w.noise(x, y, z, 3) == 0;
    }
    pub fn isRaining(w: *FakeWorld) bool {
        return w.salt & 1 == 0;
    }
    pub fn getWorldTime(w: *FakeWorld) i64 {
        return @as(i64, w.salt) * 24;
    }
    pub fn getLightBrightness(w: *FakeWorld, x: i32, y: i32, z: i32) f32 {
        return @as(f32, @floatFromInt(w.noise(x, y, z, 16))) / 15.0;
    }
    pub fn getBrightness(w: *FakeWorld, x: i32, y: i32, z: i32, min: i32) f32 {
        return @as(f32, @floatFromInt(@max(min, w.noise(x, y, z, 16)))) / 15.0;
    }
    pub fn checkChunksExist(w: *FakeWorld, _: i32, _: i32, _: i32, _: i32, _: i32, _: i32) bool {
        return @mod(w.salt, 10) != 0;
    }
    pub fn getBlockTileEntity(_: *FakeWorld, _: i32, _: i32, _: i32) @typeInfo(std.meta.Child(@FieldType(World.Hooks.VTable, "getBlockTileEntity"))).@"fn".return_type.? {
        return null;
    }
    pub fn getWorldChunkManager(_: *FakeWorld) @typeInfo(std.meta.Child(@FieldType(World.Hooks.VTable, "getWorldChunkManager"))).@"fn".return_type.? {
        @panic("no chunk manager: Java throws here and the call is not recorded");
    }
    pub fn canBlockBePlacedAt(_: *FakeWorld, _: i32, _: i32, _: i32, _: i32, _: bool, _: i32) bool {
        @panic("no block places another");
    }
    pub fn rayTraceBlocks_do(_: *FakeWorld, _: mc.Vec3D, _: mc.Vec3D, _: bool) ?mc.MovingObjectPosition {
        @panic("no block traces the world");
    }
    pub fn entityJoinedWorld(w: *FakeWorld, entity: *mc.Entity) bool {
        switch (entity.kind) {
            .item => {
                const item = oop.cast(mc.EntityItem, entity);
                const s = item.item;
                w.record("join", .{ @as([]const u8, "EntityItem"), s.item_id, s.stack_size, s.item_damage, entity.pos_x, entity.pos_y, entity.pos_z, item.delay_before_can_pickup });
                std.heap.smp_allocator.destroy(item);
            },
            inline else => |k| w.record("join", .{ className(k.Type()), entity.pos_x, entity.pos_y, entity.pos_z }),
        }
        return true;
    }
};

fn className(comptime T: type) []const u8 {
    const name = @typeName(T);
    return name[(std.mem.lastIndexOfScalar(u8, name, '.') orelse unreachable) + 1 ..];
}

// Logs the calls Java's FakeWorld logs and forwards the ones FakeWorld implements.
// Fake is the world: its `from`, `record` and the methods it has.
pub fn Thunk(comptime Fake: type, comptime name: []const u8, comptime Fn: type) type {
    const info = @typeInfo(Fn).@"fn";
    const R = info.return_type.?;
    // playSoundAtEntity only reaches the world accesses, and Java's FakeWorld has none.
    const logged = (std.mem.startsWith(u8, name, "set") or R == void) and !std.mem.eql(u8, name, "playSoundAtEntity");
    const S = struct {
        fn run(p: *anyopaque, args: anytype) R {
            const w = Fake.from(p);
            if (logged) {
                if (comptime std.mem.eql(u8, name, "playAuxSFXFrom")) {
                    w.record(name, .{ args[1], args[2], args[3], args[4], args[5] });
                } else w.record(name, args);
            }
            if (@hasDecl(Fake, name)) return @call(.auto, @field(Fake, name), .{w} ++ args);
            if (R != void) @panic("the recorded world does not answer " ++ name);
        }
    };
    const P = info.param_types;
    return switch (P.len) {
        1 => struct {
            pub fn call(p: *anyopaque) R {
                return S.run(p, .{});
            }
        },
        2 => struct {
            pub fn call(p: *anyopaque, a: P[1].?) R {
                return S.run(p, .{a});
            }
        },
        3 => struct {
            pub fn call(p: *anyopaque, a: P[1].?, b: P[2].?) R {
                return S.run(p, .{ a, b });
            }
        },
        4 => struct {
            pub fn call(p: *anyopaque, a: P[1].?, b: P[2].?, c: P[3].?) R {
                return S.run(p, .{ a, b, c });
            }
        },
        5 => struct {
            pub fn call(p: *anyopaque, a: P[1].?, b: P[2].?, c: P[3].?, d: P[4].?) R {
                return S.run(p, .{ a, b, c, d });
            }
        },
        6 => struct {
            pub fn call(p: *anyopaque, a: P[1].?, b: P[2].?, c: P[3].?, d: P[4].?, e: P[5].?) R {
                return S.run(p, .{ a, b, c, d, e });
            }
        },
        7 => struct {
            pub fn call(p: *anyopaque, a: P[1].?, b: P[2].?, c: P[3].?, d: P[4].?, e: P[5].?, f: P[6].?) R {
                return S.run(p, .{ a, b, c, d, e, f });
            }
        },
        8 => struct {
            pub fn call(p: *anyopaque, a: P[1].?, b: P[2].?, c: P[3].?, d: P[4].?, e: P[5].?, f: P[6].?, g: P[7].?) R {
                return S.run(p, .{ a, b, c, d, e, f, g });
            }
        },
        else => @compileError("Thunk: unsupported arity"),
    };
}

fn writeValue(gpa: std.mem.Allocator, out: *std.ArrayList(u8), v: anytype) void {
    if (@TypeOf(v) == void) return;
    (switch (@TypeOf(v)) {
        f64 => out.print(gpa, "{x:0>16}", .{@as(u64, @bitCast(v))}),
        f32 => out.print(gpa, "{x:0>8}", .{@as(u32, @bitCast(v))}),
        i32 => out.print(gpa, "{d}", .{v}),
        bool => out.print(gpa, "{}", .{v}),
        []const u8 => out.appendSlice(gpa, v),
        ?[]const u8 => out.appendSlice(gpa, v orelse "null"),
        *AxisAlignedBB => writeBounds(gpa, out, v),
        ?*AxisAlignedBB => if (v) |b| writeBounds(gpa, out, b) else out.appendSlice(gpa, "null"),
        ?mc.MovingObjectPosition => if (v) |m| out.print(gpa, "{d},{d},{d},{d},{x:0>16},{x:0>16},{x:0>16}", .{
            m.block_x,                             m.block_y,                             m.block_z,                             m.side_hit,
            @as(u64, @bitCast(m.hit_vec.x_coord)), @as(u64, @bitCast(m.hit_vec.y_coord)), @as(u64, @bitCast(m.hit_vec.z_coord)),
        }) else out.appendSlice(gpa, "null"),
        else => @compileError("writeValue: unsupported type " ++ @typeName(@TypeOf(v))),
    }) catch @panic("OOM");
}

fn writeBounds(gpa: std.mem.Allocator, out: *std.ArrayList(u8), b: anytype) !void {
    inline for (.{ b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z }, 0..) |v, k| {
        try out.print(gpa, "{s}{x:0>16}", .{ if (k > 0) "," else "", @as(u64, @bitCast(v)) });
    }
}

const Args = struct {
    x: i32,
    y: i32,
    z: i32,
    face: i32,
    other: i32,
    meta: i32,
    chance: f32,
    ray: [6]f64,
    tick: java.Random,

    fn init(w: *FakeWorld, seed: i64) Args {
        var a: Args = undefined;
        a.x = w.ox;
        a.y = w.oy;
        a.z = w.oz;
        var s: java.Random = .init(seed + 2);
        a.face = s.nextIntBound(6);
        a.other = w.palette[@intCast(s.nextIntBound(w.palette.len))];
        a.meta = w.getBlockMetadata(a.x, a.y, a.z);
        a.chance = s.nextFloat();
        for (&a.ray) |*v| v.* = s.nextDouble() * 3.0 - 1.0;
        for ([_]i32{ a.x, a.y, a.z, a.x, a.y, a.z }, &a.ray) |base, *v| v.* += @floatFromInt(base);
        a.tick = .init(seed + 3);
        java.Math.random_source = .init(seed + 4);
        return a;
    }
};

const methods = .{
    "updateTick",                "randomDisplayTick",    "onNeighborBlockChange",          "onBlockAdded",
    "onBlockRemoval",            "onBlockPlaced",        "onBlockDestroyedByPlayer",       "onBlockDestroyedByExplosion",
    "dropBlockAsItemWithChance", "playBlock",            "setBlockBoundsBasedOnState",     "setBlockBoundsForItemRender",
    "canPlaceBlockAt",           "canPlaceBlockOnSide",  "canBlockStay",                   "isPoweringTo",
    "isIndirectlyPoweringTo",    "shouldSideBeRendered", "getIsBlockSolid",                "getBlockTexture",
    "getBlockBrightness",        "colorMultiplier",      "getSelectedBoundingBoxFromPool", "getCollisionBoundingBoxFromPool",
    "getCollidingBoundingBoxes", "collisionRayTrace",
};

fn run(comptime method: []const u8, gpa: std.mem.Allocator, b: *Block, w: *FakeWorld, a: *Args, out: *std.ArrayList(u8)) void {
    const eql = struct {
        fn f(comptime names: []const []const u8) bool {
            for (names) |n| if (std.mem.eql(u8, n, method)) return true;
            return false;
        }
    }.f;
    const at = .{ a.x, a.y, a.z };
    const world = &w.world;
    const access = world.blockAccess();
    if (comptime eql(&.{"getCollidingBoundingBoxes"})) {
        var list: std.ArrayList(*AxisAlignedBB) = .empty;
        defer list.deinit(gpa);
        const f = struct {
            fn f(v: i32) f64 {
                return @floatFromInt(v);
            }
        }.f;
        var mask: AxisAlignedBB = .getBoundingBox(f(a.x - 1), f(a.y - 1), f(a.z - 1), f(a.x + 2), f(a.y + 2), f(a.z + 2));
        oop.virtual(Block, method, b, .{ gpa, world } ++ at ++ .{ &mask, &list });
        for (list.items) |box| {
            writeValue(gpa, out, box);
            out.append(gpa, ' ') catch @panic("OOM");
        }
        return;
    }
    const args = if (comptime eql(&.{ "updateTick", "randomDisplayTick" }))
        .{world} ++ at ++ .{&a.tick}
    else if (comptime eql(&.{"onNeighborBlockChange"}))
        .{world} ++ at ++ .{a.other}
    else if (comptime eql(&.{ "onBlockPlaced", "canPlaceBlockOnSide", "isIndirectlyPoweringTo" }))
        .{world} ++ at ++ .{a.face}
    else if (comptime eql(&.{"onBlockDestroyedByPlayer"}))
        .{world} ++ at ++ .{a.meta}
    else if (comptime eql(&.{"dropBlockAsItemWithChance"}))
        .{world} ++ at ++ .{ a.meta, a.chance }
    else if (comptime eql(&.{"playBlock"}))
        .{world} ++ at ++ .{ a.face, a.other }
    else if (comptime eql(&.{"setBlockBoundsForItemRender"}))
        .{}
    else if (comptime eql(&.{ "isPoweringTo", "shouldSideBeRendered", "getIsBlockSolid", "getBlockTexture" }))
        .{access} ++ at ++ .{a.face}
    else if (comptime eql(&.{ "setBlockBoundsBasedOnState", "getBlockBrightness", "colorMultiplier" }))
        .{access} ++ at
    else if (comptime eql(&.{"collisionRayTrace"}))
        .{world} ++ at ++ .{ mc.Vec3D.createVectorHelper(a.ray[0], a.ray[1], a.ray[2]), mc.Vec3D.createVectorHelper(a.ray[3], a.ray[4], a.ray[5]) }
    else
        .{world} ++ at;
    writeValue(gpa, out, oop.virtual(Block, method, b, args));
}

fn ported(id: i32) bool {
    return id == 0 or Block.blocksList[@intCast(id)] != null;
}

fn className2(b: *Block) []const u8 {
    return @tagName(b.kind);
}

fn expectState(r: *const fixture.Record, b: *Block, id: usize) !void {
    const gpa = std.testing.allocator;
    var text: std.ArrayList(u8) = .empty;
    defer text.deinit(gpa);
    try r.expect(i32, 0, b.block_index_in_texture);
    try r.expect(f32, 1, oop.virtual(Block, "getHardness", b, .{}));
    var entity: mc.Entity = .{};
    try r.expect(f32, 2, oop.virtual(Block, "getExplosionResistance", b, .{&entity}));
    try r.expect(f32, 3, b.slipperiness);
    try writeBounds(gpa, &text, b);
    try r.expect([]const u8, 4, text.items);
    try r.expect([]const u8, 5, b.getBlockName() orelse "null");
    try r.expect(bool, 6, b.getEnableStats());
    text.clearRetainingCapacity();
    var buf: [mc.StepSound.dir_buf_len]u8 = undefined;
    const pitch = try java.FloatingDecimal.toString(gpa, b.step_sound.getPitch());
    defer gpa.free(pitch);
    try text.print(gpa, "{s}{s}", .{ oop.virtual(mc.StepSound, "stepSoundDir", b.step_sound, .{&buf}), pitch });
    try r.expect([]const u8, 7, text.items);
    try r.expect(i32, 8, oop.virtual(Block, "getMobilityFlag", b, .{}));
    try r.expect(bool, 9, Block.tickOnLoad[id]);
    try r.expect(bool, 10, Block.opaqueCubeLookup[id]);
    try r.expect(bool, 11, Block.isBlockContainer[id]);
    try r.expect(i32, 12, Block.lightOpacity[id]);
    try r.expect(bool, 13, Block.canBlockGrass[id]);
    try r.expect(i32, 14, Block.lightValue[id]);
    try r.expect(bool, 15, Block.requiresSelfNotify[id]);
}

test "every ported block behaves like the real game's" {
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

    var log: std.ArrayList(u8) = .empty;
    defer log.deinit(gpa);
    var result: std.ArrayList(u8) = .empty;
    defer result.deinit(gpa);
    var checked: [256]u32 = @splat(0);
    const w = try gpa.create(FakeWorld);
    defer gpa.destroy(w);

    var it = fixture.iter(@embedFile("fixtures/BlockBehaviour.tsv"));
    var mismatches: u32 = 0;
    records: while (it.next()) |rec| {
        const r = &rec;
        const id: usize = @intCast(r.arg(i32, 0));
        const b = Block.blocksList[id] orelse continue;
        errdefer std.debug.print("{s} (block {d}): fixture line {d}\n", .{ className2(b), id, r.line });
        if (r.is("state")) {
            try expectState(r, b, id);
        } else if (r.is("shape")) {
            try r.expect(i32, 0, oop.virtual(Block, "tickRate", b, .{}));
            try r.expect(bool, 1, oop.virtual(Block, "isOpaqueCube", b, .{}));
            try r.expect(bool, 2, oop.virtual(Block, "renderAsNormalBlock", b, .{}));
            try r.expect(i32, 3, oop.virtual(Block, "getRenderType", b, .{}));
            try r.expect(bool, 4, oop.virtual(Block, "isCollidable", b, .{}));
            try r.expect(bool, 5, oop.virtual(Block, "canProvidePower", b, .{}));
            try r.expect(i32, 6, oop.virtual(Block, "getRenderBlockPass", b, .{}));
        } else if (r.is("textures")) {
            const meta = r.arg(i32, 1);
            var buf: [6]i32 = undefined;
            for (fixture.parseArray(i32, r.rets[0], &buf), 0..) |expected, face| {
                try std.testing.expectEqual(expected, oop.virtual(Block, "getBlockTextureFromSideAndMetadata", b, .{ @as(i32, @intCast(face)), meta }));
            }
            try r.expect(i32, 1, oop.virtual(Block, "getRenderColor", b, .{meta}));
        } else if (r.is("drops")) {
            const meta = r.arg(i32, 1);
            var rand: java.Random = .init(meta);
            try r.expect(i32, 0, oop.virtual(Block, "idDropped", b, .{ meta, &rand }));
            rand = .init(meta);
            try r.expect(i32, 1, oop.virtual(Block, "quantityDropped", b, .{&rand}));
            try r.expect(i32, 2, oop.virtual(Block, "damageDropped", b, .{meta}));
            try r.expect(bool, 3, oop.virtual(Block, "canCollideCheck", b, .{ meta, true }));
            try r.expect(bool, 4, oop.virtual(Block, "canCollideCheck", b, .{ meta, false }));
        } else {
            const seed = r.arg(i64, 1);
            w.init(gpa, @intCast(id), seed);
            defer w.log.deinit(gpa);
            // A world with a block that is not ported yet: the record waits for it.
            for (w.palette) |p| if (!ported(p)) continue :records;
            var a: Args = .init(w, seed);
            const before = .{ b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z };
            defer b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z = before;
            result.clearRetainingCapacity();
            var known = false;
            inline for (methods) |m| if (r.is(m)) {
                known = true;
                run(m, gpa, b, w, &a, &result);
            };
            if (!known) return error.UncheckedFixtureMethod;
            const bounds_after = .{ b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z };
            log.clearRetainingCapacity();
            var changed = false;
            inline for (before, bounds_after) |x, y| changed = changed or @as(u64, @bitCast(x)) != @as(u64, @bitCast(y));
            if (changed) try writeBounds(gpa, &log, b);

            const actual = .{ result.items, w.log.items.len, w.log.items[0..@min(w.log.items.len, log_limit)], a.tick.nextInt(), w.world.rand.nextInt(), log.items };
            const same = std.mem.eql(u8, r.ret([]const u8, 0), actual[0]) and r.ret(i32, 1) == actual[1] and std.mem.eql(u8, r.ret([]const u8, 2), actual[2]) and
                r.ret(i32, 3) == actual[3] and r.ret(i32, 4) == actual[4] and std.mem.eql(u8, r.ret([]const u8, 5), actual[5]);
            if (!same) {
                mismatches += 1;
                std.debug.print(
                    \\{s}.{s} (block {d}, meta {d}, face {d}, other {d}, multiplayer {}) at ({d},{d},{d}), fixture line {d}
                    \\  java: result "{s}" world calls: {s}
                    \\  zig:  result "{s}" world calls: {s}
                    \\  same draws from the tick Random: {}, from world.rand: {}; bounds after: java "{s}" zig "{s}"
                    \\
                , .{
                    className2(b),        r.method,             id,        a.meta,    a.face,                     a.other,                    w.world.multiplayer_world, a.x,       a.y, a.z, r.line,
                    r.ret([]const u8, 0), r.ret([]const u8, 2), actual[0], actual[2], r.ret(i32, 3) == actual[3], r.ret(i32, 4) == actual[4], r.ret([]const u8, 5),      actual[5],
                });
                if (mismatches >= 6) return error.ParityMismatch;
                continue;
            }
        }
        checked[id] += 1;
    }
    if (mismatches > 0) return error.ParityMismatch;
    for (Block.blocksList, checked) |b, n| if (b != null and n < 40) return error.BlockHardlyChecked;
}
