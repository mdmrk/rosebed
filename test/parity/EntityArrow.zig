const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Entity = mc.Entity;
const World = mc.World;
const Block = mc.Block;
const Arrow = mc.EntityArrow;
const Ball = mc.EntityFireball;
const Living = mc.EntityLiving;
const Player = mc.EntityPlayer;
const Sand = mc.EntityFallingSand;
const Vec3D = mc.Vec3D;

const gpa = std.testing.allocator;

const palette = [_]i32{ 1, 5, 12, 13, 8, 9, 10, 11, 51, 81, 30, 88, 78, 78, 79, 44, 53, 20, 9, 9, 1, 12 };

fn noise(x: i32, y: i32, z: i32, salt: i32) i32 {
    var h: i32 = (x *% 73428767) ^ (y *% 9122713) ^ (z *% 42317861) ^ (salt *% 1234577);
    h ^= java.int.iushr(h, 13);
    h *%= 0x5bd1e995;
    h ^= java.int.iushr(h, 15);
    return h;
}

fn bits(v: f64) u64 {
    return if (std.math.isNan(v)) 0x7ff8000000000000 else @bitCast(v);
}

fn bits32(v: f32) u32 {
    return if (std.math.isNan(v)) 0x7fc00000 else @bitCast(v);
}

const Fake = struct {
    world: World,
    salt: i32 = 0,
    density: i32 = 0,
    sea: bool = false,
    log: std.ArrayList(u8) = .empty,
    near: [3]*Entity = undefined,
    near_len: usize = 0,
    listed: [3]*Entity = undefined,

    fn from(p: *anyopaque) *Fake {
        return @ptrCast(@alignCast(p));
    }

    fn print(self: *Fake, comptime format: []const u8, args: anytype) void {
        self.log.print(gpa, format, args) catch @panic("OOM");
    }

    fn hash(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return noise(x, y, z, from(p).salt);
    }

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const w = from(p);
        if (y < 0 or y >= 128) return 0;
        const h = hash(p, x, y, z);
        if (w.sea and y >= 60 and y < 64) return if (@mod(h, 12) == 0) 78 else 9;
        const chance: i32 = if (y < 62) 9 else if (y < 64) w.density + 3 else w.density;
        return if (@mod(h, 10) < chance) palette[@intCast(@mod(h >> 8, @as(i32, palette.len)))] else 0;
    }
    fn getBlockMetadata(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return java.int.iushr(hash(p, x, y, z), 4) & 7;
    }
    fn checkChunksExist(p: *anyopaque, x: i32, y: i32, z: i32, _: i32, _: i32, _: i32) bool {
        return @mod(hash(p, x, y, z), 23) != 0;
    }
    fn canBlockBeRainedOn(p: *anyopaque, x: i32, y: i32, z: i32) bool {
        return @mod(hash(p, x, y, z) >> 3, 9) == 0;
    }
    fn getLightBrightness(p: *anyopaque, x: i32, y: i32, z: i32) f32 {
        return @as(f32, @floatFromInt(java.int.iushr(hash(p, x, y, z), 7) & 15)) / 15.0;
    }
    fn rayTrace(p: *anyopaque, a: Vec3D, b: Vec3D, liquids: bool) ?mc.MovingObjectPosition {
        return from(p).world.func_28105_a(a, b, liquids, false);
    }
    fn spawnParticle(p: *anyopaque, name: []const u8, x: f64, y: f64, z: f64, dx: f64, dy: f64, dz: f64) void {
        from(p).print("p {s} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ name, bits(x), bits(y), bits(z), bits(dx), bits(dy), bits(dz) });
    }
    fn playSoundAtEntity(p: *anyopaque, _: *Entity, name: []const u8, volume: f32, pitch: f32) void {
        from(p).print("a {s} {x:0>8} {x:0>8};", .{ name, bits32(volume), bits32(pitch) });
    }
    fn explode(world: *World, by: ?*Entity, x: f64, y: f64, z: f64, size: f32, flaming: bool) void {
        const self: *Fake = @fieldParentPtr("world", world);
        self.print("x {} {x:0>16} {x:0>16} {x:0>16} {x:0>8} {};", .{ by != null, bits(x), bits(y), bits(z), bits32(size), flaming });
    }
    fn getEntities(p: *anyopaque, skip: ?*Entity, b: *mc.AxisAlignedBB) []const *Entity {
        const w = from(p);
        w.print("q {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ bits(b.min_x), bits(b.min_y), bits(b.min_z), bits(b.max_x), bits(b.max_y), bits(b.max_z) });
        var n: usize = 0;
        for (w.near[0..w.near_len]) |e| if (e != skip) {
            w.listed[n] = e;
            n += 1;
        };
        return w.listed[0..n];
    }
    fn chunkExists(_: *anyopaque, _: i32, _: i32) bool {
        return true;
    }
};

var fake: Fake = undefined;
var accepts: [2]bool = undefined;
var scene: Scene = undefined;

fn attack(e: *Entity, by: ?*Entity, damage: i32) bool {
    fake.print("h {} {d};", .{ by != null, damage });
    return accepts[if (e == &scene.targets[0].?.base) 0 else 1];
}

const Scene = struct {
    arrow: ?*Arrow = null,
    ball: ?*Ball = null,
    targets: [2]?*Sand = @splat(null),
    living: Living = .{},
    player: Player = .{},

    fn clear(s: *Scene) void {
        if (s.arrow) |a| a.destroy();
        if (s.ball) |b| b.destroy();
        for (s.targets) |t| if (t) |sand| sand.destroy();
        s.* = .{};
    }

    fn entity(s: *Scene) *Entity {
        return if (s.arrow) |a| &a.base else &s.ball.?.base;
    }

    fn state(s: *Scene, r: *const fixture.Record, first: usize) !void {
        const e = s.entity();
        const b = e.bounding_box;
        const a: [3]f64 = if (s.ball) |f| .{ f.field_9405_b, f.field_9404_c, f.field_9403_d } else .{ 0, 0, 0 };
        try r.expectHashDoubles(first, &.{ e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z, b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z, a[0], a[1], a[2] });
        const floats = [_]f32{ e.rotation_yaw, e.rotation_pitch, e.prev_rotation_yaw, e.prev_rotation_pitch, e.width, e.height, e.y_offset, e.y_size };
        var float_buf: [8]f32 = undefined;
        for (floats, fixture.parseArray(f32, r.rets[first + 1], &float_buf)) |actual, expected| {
            try std.testing.expectEqual(bits32(expected), bits32(actual));
        }
        var int_buf: [16]i32 = undefined;
        const expected = fixture.parseArray(i32, r.rets[first + 2], &int_buf);
        const dead: i32 = @intFromBool(e.is_dead);
        const attacked: i32 = @intFromBool(e.been_attacked);
        if (s.arrow) |f| {
            const ints = [_]i32{ f.x_tile, f.y_tile, f.z_tile, f.in_tile, f.field_28019_h, @intFromBool(f.in_ground), @intFromBool(f.does_arrow_belong_to_player), f.arrow_shake, f.ticks_in_ground, f.ticks_in_air, dead, e.fire, attacked };
            try std.testing.expectEqualSlices(i32, expected, &ints);
        } else {
            const f = s.ball.?;
            const ints = [_]i32{ f.field_9402_e, f.field_9401_f, f.field_9400_g, f.field_9399_h, @intFromBool(f.field_9398_i), f.field_9406_a, f.field_9396_k, f.field_9395_l, dead, e.fire, attacked };
            try std.testing.expectEqualSlices(i32, expected, &ints);
        }
        try r.expectHashBytes(first + 3, fake.log.items);
        fake.log.clearRetainingCapacity();
    }
};

// The seed `new Random()` mixes is a multiple of this odd number; its inverse picks the multiple.
fn chooseUnseeded(seed: i64) void {
    const step: u64 = 1181783497276652981;
    var inverse: u64 = 1;
    for (0..6) |_| inverse *%= 2 -% step *% inverse;
    java.Random.unseeded_count.store(@as(u64, @bitCast(seed)) *% inverse, .monotonic);
}

test "arrows and fireballs behave as in b1.7.3" {
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();
    const saved_random = java.Math.random_source;
    defer java.Math.random_source = saved_random;
    const saved_unseeded = java.Random.unseeded_count.load(.monotonic);
    defer java.Random.unseeded_count.store(saved_unseeded, .monotonic);

    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = Fake.getBlockId;
    vtable.getBlockMetadata = Fake.getBlockMetadata;
    vtable.checkChunksExist = Fake.checkChunksExist;
    vtable.canBlockBeRainedOn = Fake.canBlockBeRainedOn;
    vtable.getLightBrightness = Fake.getLightBrightness;
    vtable.rayTraceBlocks_do = Fake.rayTrace;
    vtable.spawnParticle = Fake.spawnParticle;
    vtable.playSoundAtEntity = Fake.playSoundAtEntity;
    vtable.getEntitiesWithinAABBExcludingEntity = Fake.getEntities;
    var chunks: mc.IChunkProvider.VTable = undefined;
    chunks.chunkExists = Fake.chunkExists;

    fake = .{ .world = .{ .rand = .init(0), .gpa = gpa } };
    defer fake.log.deinit(gpa);
    defer fake.world.colliding_bounding_boxes.deinit(gpa);
    fake.world.hooks = .{ .ptr = &fake, .vtable = &vtable };
    fake.world.chunk_provider = .{ .ptr = &fake, .vtable = &chunks };
    fake.world.explosion_hook = Fake.explode;

    scene = .{};
    defer scene.clear();

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/EntityArrow.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        mc.AxisAlignedBB.clearBoundingBoxPool();
        if (r.is("new")) {
            scene.clear();
            fake.log.clearRetainingCapacity();
            const ball = r.arg(bool, 0);
            const kind = r.arg(i32, 1);
            fake.salt = r.arg(i32, 2);
            fake.density = r.arg(i32, 3);
            fake.sea = r.arg(bool, 4);
            fake.world.multiplayer_world = r.arg(bool, 5);
            fake.world.singleplayer_world = r.arg(bool, 5);
            java.Math.random_source = .init(r.arg(i64, 6));
            const seed = r.arg(i64, 7);
            const x = r.arg(f64, 8);
            const y = r.arg(f64, 9);
            const z = r.arg(f64, 10);

            const shooter = if (kind == 3) &scene.player.base else &scene.living;
            const s = &shooter.base;
            s.world_obj = &fake.world;
            s.width = 0.6;
            s.height = r.arg(f32, 13);
            s.rotation_yaw = r.arg(f32, 11);
            s.rotation_pitch = r.arg(f32, 12);
            s.setPosition(x, y, z);
            shooter.health = 0;

            var accel_buf: [3]f64 = undefined;
            const a = fixture.parseArray(f64, r.args[14], &accel_buf);
            chooseUnseeded(seed);
            if (ball) {
                scene.ball = switch (kind) {
                    0 => Ball.initWorld(&fake.world),
                    1 => Ball.initAt(&fake.world, x, y, z, a[0], a[1], a[2]),
                    else => Ball.init(&fake.world, shooter, a[0], a[1], a[2]),
                };
                // The Java probe seeds in `setSize`.
                if (kind < 2) scene.ball.?.base.rand = .init(seed);
            } else {
                scene.arrow = switch (kind) {
                    0 => Arrow.initWorld(&fake.world),
                    1 => Arrow.initAt(&fake.world, x, y, z),
                    else => Arrow.init(&fake.world, shooter),
                };
                if (kind < 2) scene.arrow.?.base.rand = .init(seed);
            }

            var at_buf: [6]f64 = undefined;
            const at = fixture.parseArray(f64, r.args[15], &at_buf);
            fake.near_len = 0;
            for (0..2) |i| {
                const sand = Sand.create(&fake.world, at[i * 3], at[i * 3 + 1], at[i * 3 + 2], 12);
                sand.base.attack_hook = attack;
                scene.targets[i] = sand;
                accepts[i] = r.arg(bool, 16 + i);
                if (r.arg(bool, 18 + i)) {
                    fake.near[fake.near_len] = &sand.base;
                    fake.near_len += 1;
                }
            }
            if (r.arg(bool, 20)) {
                fake.near[fake.near_len] = s;
                fake.near_len += 1;
            }
            try scene.state(r, 0);
            continue;
        }

        const e = scene.entity();
        if (r.is("onUpdate")) {
            oop.virtual(Entity, "onUpdate", e, .{});
            try scene.state(r, 0);
        } else if (r.is("setVelocity")) {
            oop.virtual(Entity, "setVelocity", e, .{ r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2) });
            try scene.state(r, 0);
        } else if (r.is("prevRotation")) {
            e.prev_rotation_yaw = r.arg(f32, 0);
            e.prev_rotation_pitch = r.arg(f32, 1);
            try scene.state(r, 0);
        } else if (r.is("setArrowHeading")) {
            e.rand = .init(r.arg(i64, 5));
            scene.arrow.?.setArrowHeading(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f32, 3), r.arg(f32, 4));
            try scene.state(r, 0);
        } else if (r.is("targetDead")) {
            scene.targets[@intCast(r.arg(i32, 0))].?.base.is_dead = r.arg(bool, 1);
            try scene.state(r, 0);
        } else if (r.is("ticks")) {
            if (scene.arrow) |a| {
                a.ticks_in_ground = r.arg(i32, 0);
                a.arrow_shake = r.arg(i32, 1);
            } else {
                scene.ball.?.field_9396_k = r.arg(i32, 0);
                scene.ball.?.field_9406_a = r.arg(i32, 1);
            }
            try scene.state(r, 0);
        } else if (r.is("writeEntityToNBT")) {
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            oop.virtual(Entity, "writeEntityToNBT", e, .{tag});
            var bytes: std.Io.Writer.Allocating = .init(gpa);
            defer bytes.deinit();
            try mc.NBTBase.writeTag(&tag.base, &bytes.writer);
            try r.expectHashBytes(0, bytes.written());
        } else if (r.is("readEntityFromNBT")) {
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            try tag.setShort("xTile", @truncate(r.arg(i32, 0)));
            try tag.setShort("yTile", @truncate(r.arg(i32, 1)));
            try tag.setShort("zTile", @truncate(r.arg(i32, 2)));
            try tag.setByte("inTile", @truncate(r.arg(i32, 3)));
            try tag.setByte("inData", @truncate(r.arg(i32, 4)));
            try tag.setByte("shake", @truncate(r.arg(i32, 5)));
            try tag.setByte("inGround", @truncate(r.arg(i32, 6)));
            try tag.setByte("player", @truncate(r.arg(i32, 7)));
            oop.virtual(Entity, "readEntityFromNBT", e, .{tag});
            try scene.state(r, 0);
        } else if (r.is("attackEntityFrom")) {
            const by: ?*Entity = switch (r.arg(i32, 0)) {
                0 => null,
                1 => &scene.living.base,
                else => &scene.targets[0].?.base,
            };
            try r.expect(bool, 0, oop.virtual(Entity, "attackEntityFrom", e, .{ by, r.arg(i32, 1) }));
            try scene.state(r, 1);
        } else if (r.is("onCollideWithPlayer")) {
            oop.virtual(Entity, "onCollideWithPlayer", e, .{&scene.player});
            try scene.state(r, 0);
        } else if (r.is("isInRangeToRenderDist")) {
            try r.expect(bool, 0, oop.virtual(Entity, "isInRangeToRenderDist", e, .{r.arg(f64, 0)}));
        } else if (r.is("getters")) {
            try r.expect(f32, 0, oop.virtual(Entity, "getShadowSize", e, .{}));
            try r.expect(f32, 1, oop.virtual(Entity, "getCollisionBorderSize", e, .{}));
            try r.expect(bool, 2, oop.virtual(Entity, "canBeCollidedWith", e, .{}));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
