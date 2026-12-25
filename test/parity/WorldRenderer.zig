const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const AxisAlignedBB = mc.AxisAlignedBB;
const Block = mc.Block;
const Chunk = mc.Chunk;
const Tessellator = mc.Tessellator;
const TileEntity = mc.TileEntity;
const World = mc.World;
const WorldRenderer = mc.WorldRenderer;

const gpa = std.testing.allocator;

const palettes = [_][]const i8{ &.{0}, &.{ 1, 3, 20, 44, 53, 50, 8, 79, 4 }, &.{ 1, 3, 20, 44 }, &.{ 8, 79 }, &.{63} };
const containers = [_]i8{ 52, 54, 63 };

// The GL calls as Java's Gl writes them.
var log: std.ArrayList(u8) = .empty;
var vertices: []const u8 = &.{};
var has_texture = false;
var has_color = false;
var has_normals = false;

fn print(comptime fmt: []const u8, args: anytype) void {
    log.print(gpa, fmt, args) catch @panic("out of memory");
}

fn floats(name: []const u8, values: []const f32) void {
    print("{s}", .{name});
    for (values) |v| print(" {x:0>8}", .{@as(u32, @bitCast(v))});
    print("\n", .{});
}

fn listSink(call: WorldRenderer.GL11.Call) void {
    switch (call) {
        .new_list => |l| print("newlist {d} {d}\n", .{ l.list, l.mode }),
        .end_list => print("endlist\n", .{}),
        .call_list => |l| print("call {d}\n", .{l}),
        .push_matrix => print("push\n", .{}),
        .pop_matrix => print("pop\n", .{}),
        .translatef => |v| floats("translate", &v),
        .scalef => |v| floats("scale", &v),
    }
}

fn sink(call: Tessellator.GL11.Call) void {
    switch (call) {
        .color4f => |v| floats("color", &v),
        .translatef => |v| floats("translate", &v),
        .tex_coord_pointer => has_texture = true,
        .color_pointer => has_color = true,
        .normal_pointer => has_normals = true,
        .vertex_pointer => |p| vertices = p.data,
        .draw_arrays => |a| {
            print("draw {d} {d}", .{ a.mode, a.count });
            for (0..@intCast(a.count)) |v| {
                for (0..7) |slot| {
                    if ((slot == 3 or slot == 4) and !has_texture or slot == 5 and !has_color or slot == 6 and !has_normals) continue;
                    print(" {x:0>8}", .{std.mem.readInt(u32, vertices[(v * 8 + slot) * 4 ..][0..4], .little)});
                }
            }
            print("\n", .{});
            has_texture = false;
            has_color = false;
            has_normals = false;
        },
        else => {},
    }
}

const Harness = struct {
    world: World = .{ .rand = .init(0) },
    provider: mc.WorldProvider = .{},
    seed: i64 = 0,
    kind: usize = 0,
    density: i32 = 0,
    light: i32 = 0,
    chunks: std.AutoHashMapUnmanaged([2]i32, *Chunk) = .empty,
    tiles: std.ArrayList(*TileEntity) = .empty,
    vtable: World.LightHooks.VTable = undefined,

    fn clear(h: *Harness) void {
        var it = h.chunks.valueIterator();
        while (it.next()) |c| c.*.deinit();
        h.chunks.clearRetainingCapacity();
        for (h.tiles.items) |t| t.destroy(gpa);
        h.tiles.clearRetainingCapacity();
    }

    fn deinit(h: *Harness) void {
        h.clear();
        h.chunks.deinit(gpa);
        h.tiles.deinit(gpa);
    }

    fn getChunk(p: *anyopaque, x: i32, z: i32) *Chunk {
        const h: *Harness = @ptrCast(@alignCast(p));
        return h.chunks.get(.{ x, z }) orelse h.makeChunk(x, z) catch @panic("chunk");
    }

    fn makeChunk(h: *Harness, x: i32, z: i32) !*Chunk {
        var r: java.Random = .init(h.seed ^ (@as(i64, x) *% 341873128712 +% @as(i64, z) *% 132897987541));
        const palette = palettes[h.kind];
        const blocks = try gpa.alloc(i8, 32768);
        for (blocks) |*b| {
            b.* = 0;
            if (r.nextIntBound(8) >= h.density) continue;
            b.* = if (h.kind == 1 and r.nextIntBound(60) == 0) containers[@intCast(r.nextIntBound(3))] else palette[@intCast(r.nextIntBound(@intCast(palette.len)))];
        }
        const c = try Chunk.initBlocks(gpa, &h.world, blocks, x, z);
        try h.chunks.put(gpa, .{ x, z }, c);
        if (h.light != 0) {
            r.nextBytes(@ptrCast(c.skylight_map.data));
            r.nextBytes(@ptrCast(c.blocklight_map.data));
        }
        for (blocks, 0..) |id, i| {
            const tile: *TileEntity = switch (id) {
                52 => &(try mc.TileEntityMobSpawner.init(gpa)).base,
                54 => &(try mc.TileEntityChest.init(gpa)).base,
                63 => &(try mc.TileEntitySign.init(gpa)).base,
                else => continue,
            };
            try h.tiles.append(gpa, tile);
            try c.setChunkBlockTileEntity(@intCast(i >> 11), @intCast(i & 127), @intCast((i >> 7) & 15), tile);
        }
        return c;
    }
};

const Camera = struct {
    visible: bool,

    pub fn isBoundingBoxInFrustum(self: *Camera, _: *const AxisAlignedBB) bool {
        return self.visible;
    }
    pub fn setPosition(_: *Camera, _: f64, _: f64, _: f64) void {}
};

fn expectLog(r: *const fixture.Record, i: usize) !void {
    try r.expectHashBytes(i, log.items);
    log.clearRetainingCapacity();
}

fn expectState(w: *const WorldRenderer, r: *const fixture.Record, first: usize) !void {
    var positions: [12]i32 = undefined;
    const pos = [_]i32{ w.pos_x, w.pos_y, w.pos_z, w.pos_x_plus, w.pos_y_plus, w.pos_z_plus, w.pos_x_clip, w.pos_y_clip, w.pos_z_clip, w.pos_x_minus, w.pos_y_minus, w.pos_z_minus };
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[first], &positions), &pos);
    var flags: i32 = 0;
    for ([_]bool{ w.skip_render_pass[0], w.skip_render_pass[1], w.needs_update, w.is_in_frustum, w.is_initialized, w.is_chunk_lit, w.skipAllRenderPasses() }, 0..) |v, i| {
        if (v) flags |= @as(i32, 1) << @intCast(i);
    }
    try r.expect(i32, first + 1, flags);
    try r.expect(f32, first + 2, w.renderer_radius);
    var buf: [6]f64 = undefined;
    const expected = fixture.parseArray(f64, r.rets[first + 3], &buf);
    if (w.renderer_bounding_box) |b| {
        try std.testing.expectEqualSlices(f64, &.{ b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z }, expected);
    } else try std.testing.expectEqual(@as(usize, 0), expected.len);
}

fn lessThan(_: void, a: [3]i32, b: [3]i32) bool {
    return std.mem.order(i32, &a, &b) == .lt;
}

fn expectTiles(r: *const fixture.Record, i: usize, tiles: []const *TileEntity, sorted: bool) !void {
    const all = try gpa.alloc([3]i32, tiles.len);
    defer gpa.free(all);
    for (tiles, all) |t, *c| c.* = .{ t.x_coord, t.y_coord, t.z_coord };
    if (sorted) std.mem.sort([3]i32, all, {}, lessThan);
    const buf = try gpa.alloc(i32, 16384);
    defer gpa.free(buf);
    const expected = fixture.parseArray(i32, r.rets[i], buf);
    try std.testing.expectEqualSlices(i32, expected, @ptrCast(all));
}

test "a world renderer compiles its chunk section as b1.7.3 does" {
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.opaqueCubeLookup = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightOpacity = @splat(0);
    Block.canBlockGrass = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();

    const old_minecraft = mc.Minecraft.the_minecraft;
    mc.Minecraft.the_minecraft = null;
    defer mc.Minecraft.the_minecraft = old_minecraft;

    Tessellator.GL11.sink = sink;
    defer Tessellator.GL11.sink = null;
    WorldRenderer.GL11.sink = listSink;
    defer WorldRenderer.GL11.sink = null;
    defer log.clearAndFree(gpa);
    const old_updates = WorldRenderer.chunks_updated;
    defer WorldRenderer.chunks_updated = old_updates;

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var h: Harness = .{};
    defer h.deinit();
    h.vtable.getChunkFromChunkCoords = Harness.getChunk;
    h.world.light_hooks = .{ .ptr = &h, .vtable = &h.vtable };
    h.world.provider = &h.provider;
    for (&h.provider.light_brightness_table, 0..) |*v, i| v.* = @as(f32, @floatFromInt(i)) / 16.0;

    var shared: std.ArrayList(*TileEntity) = .empty;
    defer shared.deinit(gpa);
    var w: WorldRenderer = .{};
    defer w.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/WorldRenderer.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("clinit")) {
            WorldRenderer.chunks_updated = r.ret(i32, 0);
        } else if (r.is("new")) {
            w.deinit(gpa);
            shared.clearRetainingCapacity();
            h.clear();
            log.clearRetainingCapacity();
            w = .init(&h.world, &shared, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4));
            try expectLog(r, 0);
            try expectState(&w, r, 1);
        } else if (r.is("setPosition")) {
            log.clearRetainingCapacity();
            w.setPosition(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
            try expectLog(r, 0);
            try expectState(&w, r, 1);
        } else if (r.is("world")) {
            h.clear();
            h.seed = r.arg(i64, 0);
            h.kind = @intCast(r.arg(i32, 1));
            h.density = r.arg(i32, 2);
            h.light = r.arg(i32, 3);
        } else if (r.is("break")) {
            const x = r.arg(i32, 0);
            const z = r.arg(i32, 2);
            const c = Harness.getChunk(&h, x >> 4, z >> 4);
            c.blocks[@intCast(((x & 15) << 11) | ((z & 15) << 7) | r.arg(i32, 1))] = 0;
        } else if (r.is("update")) {
            h.world.skylight_subtracted = r.arg(i32, 0);
            w.markDirty();
            log.clearRetainingCapacity();
            try w.updateRenderer(gpa);
            try expectLog(r, 0);
            try expectTiles(r, 1, w.tile_entity_renderers.items, false);
            try expectTiles(r, 2, shared.items, true);
            try r.expect(i32, 3, WorldRenderer.chunks_updated);
            try expectState(&w, r, 4);
        } else if (r.is("getGLCallListForPass")) {
            var camera: Camera = .{ .visible = r.arg(bool, 1) };
            w.updateInFrustrum(mc.ICamera.from(Camera, &camera));
            try r.expect(i32, 0, w.getGLCallListForPass(r.arg(i32, 0)));
        } else if (r.is("callOcclusionQueryList")) {
            // The update Java ran just before, on a renderer that is no longer dirty.
            log.clearRetainingCapacity();
            try w.updateRenderer(gpa);
            w.callOcclusionQueryList();
            try expectLog(r, 0);
        } else if (r.is("distanceToEntitySquared")) {
            var entity: mc.Entity = .{};
            entity.pos_x = r.arg(f64, 0);
            entity.pos_y = r.arg(f64, 1);
            entity.pos_z = r.arg(f64, 2);
            try r.expect(f32, 0, w.distanceToEntitySquared(&entity));
        } else if (r.is("setDontDraw")) {
            w.setDontDraw();
            try expectState(&w, r, 0);
        } else if (r.is("func_1204_c")) {
            w.func_1204_c();
            try r.expect(bool, 0, w.world_obj == null);
            try expectState(&w, r, 1);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
