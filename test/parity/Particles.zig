const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Entity = mc.Entity;
const EntityFX = mc.EntityFX;
const Tessellator = mc.Tessellator;

const gpa = std.testing.allocator;

var log: std.ArrayList(u8) = .empty;
var drawn: std.ArrayList(u8) = .empty;

const Spawn = struct { name: []const u8, values: [6]f64 };
var spawns: std.ArrayList(Spawn) = .empty;
var spawns_read: usize = 0;

fn print(comptime fmt: []const u8, args: anytype) void {
    log.print(gpa, fmt, args) catch @panic("OOM");
}

fn f(v: f32) u32 {
    return if (std.math.isNan(v)) 0x7fc00000 else @bitCast(v);
}

fn d(v: f64) u64 {
    return if (std.math.isNan(v)) 0x7ff8000000000000 else @bitCast(v);
}

fn getBlockId(_: *anyopaque, x: i32, y: i32, _: i32) i32 {
    if (y < 62) return 1;
    if (y == 62) return if ((x & 1) == 0) 9 else 1;
    if (y == 63) return if ((x & 3) == 0) 9 else if ((x & 3) == 1) 44 else 0;
    return 0;
}

fn getBlockMetadata(_: *anyopaque, x: i32, _: i32, z: i32) i32 {
    return (x +% z) & 7;
}

fn checkChunksExist(_: *anyopaque, _: i32, _: i32, _: i32, _: i32, _: i32, _: i32) bool {
    return true;
}

fn canBlockBeRainedOn(_: *anyopaque, _: i32, _: i32, _: i32) bool {
    return false;
}

fn getLightBrightness(_: *anyopaque, x: i32, y: i32, z: i32) f32 {
    return @as(f32, @floatFromInt((x *% 31 +% y *% 7 +% z) & 15)) / 15.0;
}

fn entitiesWithin(_: *anyopaque, _: ?*Entity, _: *mc.AxisAlignedBB) []const *Entity {
    return &.{};
}

fn spawnParticle(_: *anyopaque, name: []const u8, x: f64, y: f64, z: f64, a: f64, b: f64, c: f64) void {
    spawns.append(gpa, .{ .name = name, .values = .{ x, y, z, a, b, c } }) catch @panic("OOM");
}

fn chunkExists(_: *anyopaque, _: i32, _: i32) bool {
    return true;
}

fn getTexture(_: *mc.RenderEngine, name: []const u8) i32 {
    print("t{s};", .{name});
    return @intCast(name.len);
}

fn engineSink(call: mc.RenderEngine.GL11.Call) void {
    switch (call) {
        .bind_texture => |b| print("b{d};", .{b.texture}),
        else => unreachable,
    }
}

fn footstepSink(call: mc.EntityFootStepFX.GL11.Call) void {
    switch (call) {
        .disable => |v| print("d{d};", .{v}),
        .enable => |v| print("e{d};", .{v}),
        .blend_func => |v| print("f{d} {d};", .{ v[0], v[1] }),
    }
}

var vertices_logged = false;

var vertex_words: std.ArrayList(i32) = .empty;

// Position, texture and colour: the other two words of a vertex keep what was there before.
fn vertexBytes() []const u8 {
    const t = &Tessellator.instance;
    vertex_words.clearRetainingCapacity();
    var i: usize = 0;
    while (i < t.raw_buffer_index) : (i += 8) vertex_words.appendSlice(gpa, t.raw_buffer[i..][0..6]) catch @panic("OOM");
    return std.mem.sliceAsBytes(vertex_words.items);
}

// The footstep draws itself; the vertices are still there at the first GL call of `draw`.
fn tessellatorSink(call: Tessellator.GL11.Call) void {
    switch (call) {
        .color4f => |c| print("c{x} {x} {x} {x};", .{ f(c[0]), f(c[1]), f(c[2]), f(c[3]) }),
        else => if (!vertices_logged) {
            vertices_logged = true;
            print("v", .{});
            for (vertexBytes()) |b| print("{x},", .{b});
            print(";", .{});
        },
    }
}

fn managerSink(call: mc.RenderManager.ManagerCall) void {
    switch (call) {
        .render_entity_with_pos_yaw => |c| print("p{x} {x} {x} {x} {x};", .{ d(c.x), d(c.y), d(c.z), f(c.yaw), f(c.partial) }),
        else => unreachable,
    }
}

fn readEntity(r: *const fixture.Record) Entity {
    return .{
        .pos_x = r.arg(f64, 0),
        .pos_y = r.arg(f64, 1),
        .pos_z = r.arg(f64, 2),
        .motion_x = r.arg(f64, 3),
        .motion_y = r.arg(f64, 4),
        .motion_z = r.arg(f64, 5),
        .last_tick_pos_x = r.arg(f64, 6),
        .last_tick_pos_y = r.arg(f64, 7),
        .last_tick_pos_z = r.arg(f64, 8),
        .rotation_yaw = r.arg(f32, 9),
    };
}

// Makes the next `new Random()` start in the given state.
fn seedNext(state: i64) void {
    const k: u64 = 1181783497276652981;
    var inverse: u64 = 1;
    for (0..6) |_| inverse *%= 2 -% k *% inverse;
    const scrambled: u64 = @bitCast(state ^ 0x5DEECE66D);
    java.Random.unseeded_count.store(scrambled *% inverse, .monotonic);
}

fn destroy(fx: *EntityFX) void {
    const handle = fx.handle();
    handle.vtable.destroy(handle.ptr);
}

test "particles are made, moved and drawn as in b1.7.3" {
    try check(@embedFile("fixtures/Particles.tsv"));
}

// The same with seeded particles, so that it can be recorded again, and at the limits of each fade.
test "particles at the limits of their fades, landing, and with nothing to save" {
    try check(@embedFile("fixtures/ParticleEdges.tsv"));
}

fn check(tsv: []const u8) !void {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    spawns_read = 0;
    defer log.clearAndFree(gpa);
    defer drawn.clearAndFree(gpa);
    defer spawns.clearAndFree(gpa);
    defer vertex_words.clearAndFree(gpa);

    const Block = mc.Block;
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

    var vtable: mc.World.Hooks.VTable = undefined;
    vtable.getBlockId = getBlockId;
    vtable.getBlockMetadata = getBlockMetadata;
    vtable.checkChunksExist = checkChunksExist;
    vtable.canBlockBeRainedOn = canBlockBeRainedOn;
    vtable.getLightBrightness = getLightBrightness;
    vtable.getEntitiesWithinAABBExcludingEntity = entitiesWithin;
    vtable.spawnParticle = spawnParticle;
    var chunks: mc.IChunkProvider.VTable = undefined;
    chunks.chunkExists = chunkExists;
    var world: mc.World = .{ .rand = .init(0), .gpa = gpa };
    world.hooks = .{ .ptr = &world, .vtable = &vtable };
    world.chunk_provider = .{ .ptr = &world, .vtable = &chunks };
    defer world.colliding_bounding_boxes.deinit(gpa);

    const engine_hooks: mc.RenderEngine.Hooks = .{ .getTexture = getTexture };
    var engine: mc.RenderEngine = .{ .hooks = &engine_hooks };

    const saved_random = java.Math.random_source;
    const saved_count = java.Random.unseeded_count.load(.monotonic);
    mc.RenderEngine.GL11.sink = engineSink;
    mc.EntityFootStepFX.GL11.sink = footstepSink;
    Tessellator.GL11.sink = tessellatorSink;
    mc.RenderManager.sink = managerSink;
    defer {
        java.Math.random_source = saved_random;
        java.Random.unseeded_count.store(saved_count, .monotonic);
        mc.RenderEngine.GL11.sink = null;
        mc.EntityFootStepFX.GL11.sink = null;
        Tessellator.GL11.sink = null;
        mc.RenderManager.sink = null;
    }

    var item: Entity = .{};
    var collector: Entity = .{};
    var current: ?*EntityFX = null;
    defer if (current) |fx| destroy(fx);
    var footstep = false;
    var digging: ?*mc.EntityDiggingFX = null;
    // Stands in for the snowball and the slime ball: only the icon is read.
    var icon_item: mc.Item = .{ .kind = .plain };

    var it = fixture.iter(tsv);
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("item")) {
            item = readEntity(r);
        } else if (r.is("collector")) {
            collector = readEntity(r);
        } else if (r.is("new")) {
            if (current) |fx| destroy(fx);
            const name = r.args[0]["s:".len..];
            const round = r.arg(i32, 1);
            java.Math.random_source = .init(r.arg(i64, 2));
            seedNext(r.arg(i64, 3));
            const x = r.arg(f64, 4);
            const y = r.arg(f64, 5);
            const z = r.arg(f64, 6);
            const vx = r.arg(f64, 7);
            const vy = r.arg(f64, 8);
            const vz = r.arg(f64, 9);
            const scale = r.arg(f32, 10);
            const extra = r.arg(i32, 11);
            const meta = r.arg(i32, 12);
            const eql = std.mem.eql;
            footstep = eql(u8, name, "footstep");
            digging = null;
            const default = @mod(round, 2) == 0;
            const w = &world;
            current = if (eql(u8, name, "fx"))
                EntityFX.init(w, x, y, z, vx, vy, vz)
            else if (eql(u8, name, "bubble"))
                &mc.EntityBubbleFX.init(w, x, y, z, vx, vy, vz).base
            else if (eql(u8, name, "digging")) blk: {
                digging = mc.EntityDiggingFX.init(w, x, y, z, vx, vy, vz, mc.Block.blocksList[@intCast(extra)].?, 0, meta);
                break :blk &digging.?.base;
            } else if (eql(u8, name, "explode"))
                &mc.EntityExplodeFX.init(w, x, y, z, vx, vy, vz).base
            else if (eql(u8, name, "flame"))
                &mc.EntityFlameFX.init(w, x, y, z, vx, vy, vz).base
            else if (footstep)
                &mc.EntityFootStepFX.init(&engine, w, x, y, z).base
            else if (eql(u8, name, "heart"))
                &(if (default) mc.EntityHeartFX.init(w, x, y, z, vx, vy, vz) else mc.EntityHeartFX.initScaled(w, x, y, z, vx, vy, vz, scale)).base
            else if (eql(u8, name, "lava"))
                &mc.EntityLavaFX.init(w, x, y, z).base
            else if (eql(u8, name, "note"))
                &(if (default) mc.EntityNoteFX.init(w, x, y, z, vx, vy, vz) else mc.EntityNoteFX.initScaled(w, x, y, z, vx, vy, vz, scale)).base
            else if (eql(u8, name, "pickup"))
                &mc.EntityPickupFX.init(w, &item, &collector, -0.5).base
            else if (eql(u8, name, "portal"))
                &mc.EntityPortalFX.init(w, x, y, z, vx, vy, vz).base
            else if (eql(u8, name, "rain"))
                &mc.EntityRainFX.init(w, x, y, z).base
            else if (eql(u8, name, "reddust")) blk: {
                const red: f32 = @floatCast(vx);
                const green: f32 = @floatCast(vy);
                const blue: f32 = @floatCast(vz);
                break :blk &(if (default) mc.EntityReddustFX.init(w, x, y, z, red, green, blue) else mc.EntityReddustFX.initScaled(w, x, y, z, scale, red, green, blue)).base;
            } else if (eql(u8, name, "slime")) blk: {
                icon_item.icon_index = meta;
                break :blk &mc.EntitySlimeFX.init(w, x, y, z, &icon_item).base;
            } else if (eql(u8, name, "smoke"))
                &(if (default) mc.EntitySmokeFX.init(w, x, y, z, vx, vy, vz) else mc.EntitySmokeFX.initScaled(w, x, y, z, vx, vy, vz, scale)).base
            else if (eql(u8, name, "snowshovel"))
                &(if (default) mc.EntitySnowShovelFX.init(w, x, y, z, vx, vy, vz) else mc.EntitySnowShovelFX.initScaled(w, x, y, z, vx, vy, vz, scale)).base
            else
                &mc.EntitySplashFX.init(w, x, y, z, vx, vy, vz).base.base;
            try r.expect(i32, 0, oop.virtual(EntityFX, "getFXLayer", current.?, .{}));
            try std.testing.expect(!oop.virtual(Entity, "canTriggerWalking", &current.?.base, .{}));
        } else if (r.is("state")) {
            const fx = current.?;
            const e = &fx.base;
            for ([_]f64{ e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z }, 0..) |v, i| try r.expect(f64, i, v);
            try r.expect(i32, 6, fx.particle_age);
            try r.expect(i32, 7, fx.particle_max_age);
            try r.expect(i32, 8, fx.particle_texture_index);
            for ([_]f32{ fx.particle_scale, fx.particle_gravity, fx.particle_red, fx.particle_green, fx.particle_blue }, 9..) |v, i| try r.expect(f32, i, v);
            try r.expect(bool, 14, e.is_dead);
            try r.expect(bool, 15, e.on_ground);
            try r.expect(i64, 16, e.rand.seed);
            try r.expect(i64, 17, java.Math.random_source.seed);
            try r.expect(f32, 18, oop.virtual(Entity, "getEntityBrightness", e, .{0.5}));
        } else if (r.is("func_4041_a")) {
            _ = digging.?.func_4041_a(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
        } else if (r.is("func_407_b")) {
            _ = current.?.func_407_b(r.arg(f32, 0));
        } else if (r.is("func_405_d")) {
            _ = current.?.func_405_d(r.arg(f32, 0));
        } else if (r.is("motion")) {
            const e = &current.?.base;
            e.motion_x = r.arg(f64, 0);
            e.motion_y = r.arg(f64, 1);
            e.motion_z = r.arg(f64, 2);
        } else if (r.is("ground")) {
            current.?.base.on_ground = true;
        } else if (r.is("brightness")) {
            try r.expect(f32, 0, oop.virtual(Entity, "getEntityBrightness", &current.?.base, .{r.arg(f32, 0)}));
        } else if (r.is("nbt")) {
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            oop.virtual(Entity, "writeEntityToNBT", &current.?.base, .{tag});
            oop.virtual(Entity, "readEntityFromNBT", &current.?.base, .{tag});
            try r.expect(i32, 0, @intCast(tag.entries.items.len));
        } else if (r.is("tick")) {
            try std.testing.expectEqual(spawns.items.len, spawns_read);
            oop.virtual(EntityFX, "onUpdate", current.?, .{});
        } else if (r.is("spawnParticle")) {
            const s = spawns.items[spawns_read];
            spawns_read += 1;
            try std.testing.expectEqualStrings(r.args[0]["s:".len..], s.name);
            for (s.values, 1..) |v, i| try std.testing.expectEqual(d(r.arg(f64, i)), d(v));
        } else if (r.is("render")) {
            EntityFX.interp_pos_x = r.arg(f64, 6);
            EntityFX.interp_pos_y = r.arg(f64, 7);
            EntityFX.interp_pos_z = r.arg(f64, 8);
            const t = &Tessellator.instance;
            log.clearRetainingCapacity();
            drawn.clearRetainingCapacity();
            vertices_logged = false;
            if (!footstep) t.startDrawingQuads();
            oop.virtual(EntityFX, "renderParticle", current.?, .{ t, r.arg(f32, 0), r.arg(f32, 1), r.arg(f32, 2), r.arg(f32, 3), r.arg(f32, 4), r.arg(f32, 5) });
            if (!footstep) {
                try drawn.appendSlice(gpa, vertexBytes());
                t.is_drawing = false;
            }
            try r.expectHashBytes(0, drawn.items);
            try r.expectHashBytes(1, log.items);
            try r.expect(f32, 2, current.?.particle_scale);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
