const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Entity = mc.Entity;
const World = mc.World;
const Block = mc.Block;
const Snowball = mc.EntitySnowball;
const Egg = mc.EntityEgg;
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
    fn joined(p: *anyopaque, e: *Entity) bool {
        from(p).print("j {x:0>16} {x:0>16} {x:0>16} {x:0>8} {x:0>8};", .{ bits(e.pos_x), bits(e.pos_y), bits(e.pos_z), bits32(e.rotation_yaw), bits32(e.rotation_pitch) });
        gpa.destroy(e);
        return true;
    }
    fn chunkExists(_: *anyopaque, _: i32, _: i32) bool {
        return true;
    }
};

var fake: Fake = undefined;
var scene: Scene = undefined;

fn newChicken(world: *World) *Entity {
    const chick = gpa.create(Entity) catch @panic("OOM");
    chick.* = .{ .world_obj = world };
    return chick;
}

fn attack(_: *Entity, by: ?*Entity, damage: i32) bool {
    fake.print("h {} {d};", .{ by != null, damage });
    return false;
}

const Scene = struct {
    snowball: ?*Snowball = null,
    egg: ?*Egg = null,
    targets: [2]?*Sand = @splat(null),
    living: Living = .{},
    player: Player = .{},
    stranger: Player = .{},

    fn clear(s: *Scene) void {
        if (s.snowball) |a| a.destroy();
        if (s.egg) |b| b.destroy();
        for (s.targets) |t| if (t) |sand| sand.destroy();
        s.* = .{};
    }

    fn entity(s: *Scene) *Entity {
        return if (s.snowball) |a| &a.base else &s.egg.?.base;
    }

    fn state(s: *Scene, r: *const fixture.Record, first: usize) !void {
        const e = s.entity();
        const b = e.bounding_box;
        try r.expectHashDoubles(first, &.{ e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z, b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z, e.last_tick_pos_x, e.last_tick_pos_y, e.last_tick_pos_z });
        const floats = [_]f32{ e.rotation_yaw, e.rotation_pitch, e.prev_rotation_yaw, e.prev_rotation_pitch, e.width, e.height, e.y_offset, e.y_size };
        var float_buf: [8]f32 = undefined;
        for (floats, fixture.parseArray(f32, r.rets[first + 1], &float_buf)) |actual, expected| {
            try std.testing.expectEqual(bits32(expected), bits32(actual));
        }
        var int_buf: [16]i32 = undefined;
        const expected = fixture.parseArray(i32, r.rets[first + 2], &int_buf);
        const dead: i32 = @intFromBool(e.is_dead);
        const attacked: i32 = @intFromBool(e.been_attacked);
        if (s.snowball) |f| {
            const ints = [_]i32{ f.x_tile_snowball, f.y_tile_snowball, f.z_tile_snowball, f.in_tile_snowball, @intFromBool(f.in_ground_snowball), f.shake_snowball, f.ticks_in_ground_snowball, f.ticks_in_air_snowball, dead, e.fire, attacked };
            try std.testing.expectEqualSlices(i32, expected, &ints);
        } else {
            const f = s.egg.?;
            const ints = [_]i32{ f.field_20056_b, f.field_20055_c, f.field_20054_d, f.field_20053_e, @intFromBool(f.field_20052_f), f.field_20057_a, f.field_20050_h, f.field_20049_i, dead, e.fire, attacked };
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

test "snowballs and eggs behave as in b1.7.3" {
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();
    const saved_unseeded = java.Random.unseeded_count.load(.monotonic);
    defer java.Random.unseeded_count.store(saved_unseeded, .monotonic);
    const saved_chicken = Egg.new_chicken;
    defer Egg.new_chicken = saved_chicken;
    Egg.new_chicken = newChicken;

    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = Fake.getBlockId;
    vtable.getBlockMetadata = Fake.getBlockMetadata;
    vtable.checkChunksExist = Fake.checkChunksExist;
    vtable.canBlockBeRainedOn = Fake.canBlockBeRainedOn;
    vtable.getLightBrightness = Fake.getLightBrightness;
    vtable.rayTraceBlocks_do = Fake.rayTrace;
    vtable.spawnParticle = Fake.spawnParticle;
    vtable.playSoundAtEntity = Fake.playSoundAtEntity;
    vtable.entityJoinedWorld = Fake.joined;
    vtable.getEntitiesWithinAABBExcludingEntity = Fake.getEntities;
    var chunks: mc.IChunkProvider.VTable = undefined;
    chunks.chunkExists = Fake.chunkExists;

    fake = .{ .world = .{ .rand = .init(0), .gpa = gpa } };
    defer fake.log.deinit(gpa);
    defer fake.world.colliding_bounding_boxes.deinit(gpa);
    fake.world.hooks = .{ .ptr = &fake, .vtable = &vtable };
    fake.world.chunk_provider = .{ .ptr = &fake, .vtable = &chunks };

    scene = .{};
    defer scene.clear();

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/EntitySnowball.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        mc.AxisAlignedBB.clearBoundingBoxPool();
        if (r.is("new")) {
            scene.clear();
            fake.log.clearRetainingCapacity();
            const egg = r.arg(bool, 0);
            const kind = r.arg(i32, 1);
            fake.salt = r.arg(i32, 2);
            fake.density = r.arg(i32, 3);
            fake.sea = r.arg(bool, 4);
            fake.world.multiplayer_world = r.arg(bool, 5);
            fake.world.singleplayer_world = r.arg(bool, 5);
            const seed = r.arg(i64, 6);
            const x = r.arg(f64, 7);
            const y = r.arg(f64, 8);
            const z = r.arg(f64, 9);

            const shooter = if (kind == 3) &scene.player.base else &scene.living;
            const s = &shooter.base;
            s.world_obj = &fake.world;
            s.width = 0.6;
            s.height = r.arg(f32, 12);
            s.rotation_yaw = r.arg(f32, 10);
            s.rotation_pitch = r.arg(f32, 11);
            s.setPosition(x, y, z);
            shooter.health = 0;

            chooseUnseeded(seed);
            if (egg) {
                scene.egg = switch (kind) {
                    0 => Egg.initWorld(&fake.world),
                    1 => Egg.initAt(&fake.world, x, y, z),
                    else => Egg.init(&fake.world, shooter),
                };
            } else {
                scene.snowball = switch (kind) {
                    0 => Snowball.initWorld(&fake.world),
                    1 => Snowball.initAt(&fake.world, x, y, z),
                    else => Snowball.init(&fake.world, shooter),
                };
            }
            // The Java probe seeds in `setSize`.
            if (kind < 2) scene.entity().rand = .init(seed);

            var at_buf: [6]f64 = undefined;
            const at = fixture.parseArray(f64, r.args[13], &at_buf);
            fake.near_len = 0;
            for (0..2) |i| {
                const sand = Sand.create(&fake.world, at[i * 3], at[i * 3 + 1], at[i * 3 + 2], 12);
                sand.base.attack_hook = attack;
                scene.targets[i] = sand;
                if (r.arg(bool, 14 + i)) {
                    fake.near[fake.near_len] = &sand.base;
                    fake.near_len += 1;
                }
            }
            if (r.arg(bool, 16)) {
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
        } else if (r.is("setHeading")) {
            e.rand = .init(r.arg(i64, 5));
            if (scene.snowball) |a| {
                a.setSnowballHeading(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f32, 3), r.arg(f32, 4));
            } else {
                scene.egg.?.setEggHeading(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f32, 3), r.arg(f32, 4));
            }
            try scene.state(r, 0);
        } else if (r.is("targetDead")) {
            scene.targets[@intCast(r.arg(i32, 0))].?.base.is_dead = r.arg(bool, 1);
            try scene.state(r, 0);
        } else if (r.is("ticks")) {
            if (scene.snowball) |a| {
                a.ticks_in_ground_snowball = r.arg(i32, 0);
                a.shake_snowball = r.arg(i32, 1);
            } else {
                scene.egg.?.field_20050_h = r.arg(i32, 0);
                scene.egg.?.field_20057_a = r.arg(i32, 1);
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
            try tag.setByte("shake", @truncate(r.arg(i32, 4)));
            try tag.setByte("inGround", @truncate(r.arg(i32, 5)));
            oop.virtual(Entity, "readEntityFromNBT", e, .{tag});
            try scene.state(r, 0);
        } else if (r.is("onCollideWithPlayer")) {
            oop.virtual(Entity, "onCollideWithPlayer", e, .{if (r.arg(bool, 0)) &scene.player else &scene.stranger});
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
