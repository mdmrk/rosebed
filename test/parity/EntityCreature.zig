const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Entity = mc.Entity;
const World = mc.World;
const Block = mc.Block;
const Living = mc.EntityLiving;
const Creature = mc.EntityCreature;
const Flying = mc.EntityFlying;
const Slime = mc.EntitySlime;
const Tnt = mc.EntityTNTPrimed;
const Bolt = mc.EntityLightningBolt;
const Player = mc.EntityPlayer;
const Item = mc.EntityItem;
const Vec3D = mc.Vec3D;

const gpa = std.testing.allocator;

const palette = [_]i32{ 1, 5, 12, 13, 8, 9, 10, 11, 51, 81, 30, 88, 79, 79, 44, 53, 20, 65, 65, 65, 78, 9 };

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
    liquid: i32 = 0,
    paths: i32 = 0,
    log: std.ArrayList(u8) = .empty,
    near: [2]*Entity = undefined,
    near_len: usize = 0,
    out: [2]*Entity = undefined,
    chunk: *mc.Chunk = undefined,

    fn from(p: *anyopaque) *Fake {
        return @ptrCast(@alignCast(p));
    }

    fn of(world: *World) *Fake {
        return @fieldParentPtr("world", world);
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
        if (w.liquid != 0 and y >= 60 and y < 64) return if (@mod(h, 12) == 0) 65 else w.liquid;
        const chance: i32 = if (y < 62) 8 else if (y < 64) w.density + 2 else w.density;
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
    fn setBlockWithNotify(p: *anyopaque, x: i32, y: i32, z: i32, id: i32) bool {
        from(p).print("s {d} {d} {d} {d};", .{ x, y, z, id });
        return @mod(hash(p, x, y, z) >> 5, 4) != 0;
    }
    fn rayTrace(p: *anyopaque, a: Vec3D, b: Vec3D, _: bool) ?mc.MovingObjectPosition {
        from(p).print("t {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ bits(a.x_coord), bits(a.y_coord), bits(a.z_coord), bits(b.x_coord), bits(b.y_coord), bits(b.z_coord) });
        const x = java.int.d2i(@floor(a.x_coord * 4));
        const y = java.int.d2i(@floor(a.y_coord * 4));
        const z = java.int.d2i(@floor(a.z_coord * 4));
        if (@mod(hash(p, x, y, z) >> 11, 3) != 0) return null;
        return .initTile(x, y, z, 1, a);
    }
    fn spawnParticle(p: *anyopaque, name: []const u8, x: f64, y: f64, z: f64, dx: f64, dy: f64, dz: f64) void {
        from(p).print("p {s} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ name, bits(x), bits(y), bits(z), bits(dx), bits(dy), bits(dz) });
    }
    fn playSoundAtEntity(p: *anyopaque, _: *Entity, name: []const u8, volume: f32, pitch: f32) void {
        from(p).print("a {s} {x:0>8} {x:0>8};", .{ name, bits32(volume), bits32(pitch) });
    }
    fn playSoundEffect(p: *anyopaque, x: f64, y: f64, z: f64, name: []const u8, volume: f32, pitch: f32) void {
        from(p).print("e {x:0>16} {x:0>16} {x:0>16} {s} {x:0>8} {x:0>8};", .{ bits(x), bits(y), bits(z), name, bits32(volume), bits32(pitch) });
    }
    fn explode(world: *World, by: ?*Entity, x: f64, y: f64, z: f64, size: f32, flaming: bool) void {
        of(world).print("x {} {x:0>16} {x:0>16} {x:0>16} {x:0>8} {};", .{ by != null, bits(x), bits(y), bits(z), bits32(size), flaming });
    }
    fn entityJoinedWorld(p: *anyopaque, e: *Entity) bool {
        if (e.kind == .slime) {
            const slime = oop.cast(Slime, e);
            from(p).print("S {d} {d} {x:0>16} {x:0>16} {x:0>16} {x:0>8} {x:0>8} {x:0>16};", .{ slime.getSlimeSize(), slime.base.health, bits(e.pos_x), bits(e.pos_y), bits(e.pos_z), bits32(e.rotation_yaw), bits32(e.width), bits(e.bounding_box.min_y) });
            slime.destroy();
        } else {
            const item = oop.cast(Item, e);
            from(p).print("j {d} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ item.item.item_id, bits(e.pos_x), bits(e.pos_y), bits(e.pos_z), bits(e.motion_x), bits(e.motion_z) });
            item.destroy();
        }
        return true;
    }
    fn getEntities(p: *anyopaque, skip: ?*Entity, _: *mc.AxisAlignedBB) []const *Entity {
        const w = from(p);
        var n: usize = 0;
        for (w.near[0..w.near_len]) |e| {
            if (e != skip) {
                w.out[n] = e;
                n += 1;
            }
        }
        return w.out[0..n];
    }
    fn getClosestPlayer(_: *anyopaque, x: f64, y: f64, z: f64, radius: f64) ?*Player {
        const e = oop.cast(Entity, &scene.player);
        const dx = e.pos_x - x;
        const dy = e.pos_y - y;
        const dz = e.pos_z - z;
        return if (radius < 0.0 or dx * dx + dy * dy + dz * dz < radius * radius) &scene.player else null;
    }
    fn chunkExists(_: *anyopaque, _: i32, _: i32) bool {
        return true;
    }
    fn provideChunk(p: *anyopaque, _: std.mem.Allocator, x: i32, z: i32) anyerror!*mc.Chunk {
        const w = from(p);
        w.chunk.x_position = x;
        w.chunk.z_position = z;
        return w.chunk;
    }

    fn path(self: *Fake, e: *Entity) ?*mc.PathEntity {
        self.paths += 1;
        const n: usize = @intCast(@mod(noise(self.paths, 99, 3, self.salt), 5));
        if (n == 0) return null;
        var points: [4]mc.PathPoint = undefined;
        var refs: [4]*mc.PathPoint = undefined;
        for (0..n) |k| {
            const h = noise(self.paths, @intCast(k), 7, self.salt);
            points[k] = .init(java.int.d2i(@floor(e.pos_x)) + (h & 7) - 3, java.int.d2i(@floor(e.pos_y)) + (java.int.iushr(h, 3) & 3) - 1, java.int.d2i(@floor(e.pos_z)) + (java.int.iushr(h, 5) & 7) - 3);
            refs[k] = &points[k];
        }
        return mc.PathEntity.create(gpa, refs[0..n]) catch @panic("OOM");
    }

    fn pathHook(world: *World, e: *Entity, target: ?*Entity, x: i32, y: i32, z: i32, range: f32) ?*mc.PathEntity {
        const self = of(world);
        if (target) |t| {
            self.print("P {d} {x:0>8};", .{ scene.indexOf(t), bits32(range) });
        } else {
            self.print("Q {d} {d} {d} {x:0>8};", .{ x, y, z, bits32(range) });
        }
        return self.path(e);
    }
};

var fake: Fake = undefined;

// What the overrides of the Java probe creature answer.
var config: struct { find: i32 = -1, ceased: bool = false, sets: bool = false, accept: bool = false } = .{};

const hooks: Creature.TestHooks = .{
    .isMovementCeased = isCeased,
    .attackEntity = attackEntity,
    .attackBlockedEntity = attackBlocked,
    .getBlockPathWeight = weight,
    .findPlayerToAttack = find,
};

fn isCeased(_: *Creature) bool {
    return config.ceased;
}
fn attackEntity(c: *Creature, target: *Entity, distance: f32) void {
    fake.print("A {d} {x:0>8};", .{ scene.indexOf(target), bits32(distance) });
    if (config.sets) c.has_attacked = true;
}
fn attackBlocked(_: *Creature, target: *Entity, distance: f32) void {
    fake.print("B {d} {x:0>8};", .{ scene.indexOf(target), bits32(distance) });
}
fn weight(_: *Creature, x: i32, y: i32, z: i32) f32 {
    return @as(f32, @floatFromInt(@mod(noise(x, y, z, fake.salt +% 1), 21) - 10)) / 4.0;
}
fn find(_: *Creature) ?*Entity {
    return if (config.find < 0) null else scene.known(config.find);
}

fn playerAttacked(_: *Entity, _: ?*Entity, damage: i32) bool {
    fake.print("h {d};", .{damage});
    return config.accept;
}

const Scene = struct {
    kind: i32 = 0,
    creature: Creature = .{},
    flying: Flying = .{},
    slime: ?*Slime = null,
    tnt: ?*Tnt = null,
    bolt: ?*Bolt = null,
    other: Living = .{},
    rider: Entity = .{},
    player: Player = .{},
    live: bool = false,
    seed: i64 = 0,
    x: f64 = 0,
    y: f64 = 0,
    z: f64 = 0,

    fn clear(s: *Scene) void {
        if (s.live) {
            if (s.kind == 0) s.creature.deinit();
            if (s.kind == 1) s.flying.base.base.deinit();
            if (s.slime) |e| e.destroy();
            if (s.tnt) |e| e.destroy();
            if (s.bolt) |e| e.destroy();
            s.other.base.deinit();
            s.rider.deinit();
        }
        s.* = .{};
    }

    fn actor(s: *Scene) *Entity {
        return switch (s.kind) {
            0 => oop.cast(Entity, &s.creature),
            1 => oop.cast(Entity, &s.flying),
            2 => oop.cast(Entity, s.slime.?),
            3 => &s.tnt.?.base,
            else => oop.cast(Entity, s.bolt.?),
        };
    }

    fn known(s: *Scene, i: i32) *Entity {
        return switch (i) {
            0 => oop.cast(Entity, &s.player),
            1 => &s.rider,
            else => &s.other.base,
        };
    }

    fn indexOf(s: *Scene, e: ?*Entity) i32 {
        for (0..3) |i| {
            if (e == s.known(@intCast(i))) return @intCast(i);
        }
        return -1;
    }

    fn state(s: *Scene, r: *const fixture.Record, first: usize) !void {
        const e = s.actor();
        const o = &s.other.base;
        const b = e.bounding_box;
        try r.expectHashDoubles(first, &.{ e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z, b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z, e.prev_pos_x, e.prev_pos_y, e.prev_pos_z, s.rider.motion_x, s.rider.motion_y, s.rider.motion_z, o.pos_x, o.pos_z, o.motion_x, o.motion_z });
        var floats: std.ArrayList(f32) = .empty;
        defer floats.deinit(gpa);
        var ints: std.ArrayList(i32) = .empty;
        defer ints.deinit(gpa);
        try floats.appendSlice(gpa, &.{ e.rotation_yaw, e.rotation_pitch, e.prev_rotation_yaw, e.prev_rotation_pitch, e.y_size, e.y_offset, e.width, e.height, e.fall_distance });
        try ints.appendSlice(gpa, &.{ @intFromBool(e.on_ground), @intFromBool(e.is_dead), @intFromBool(e.is_collided_horizontally), e.fire, e.air, @intFromBool(e.been_attacked), @intFromBool(e.prevent_entity_spawning), e.hearts_life, s.other.health, o.fire, @intFromBool(s.rider.been_attacked), s.rider.fire, fake.world.field_27172_i });
        if (oop.instanceOf(Living, e)) {
            const m = oop.cast(Living, e);
            try floats.appendSlice(gpa, &.{ m.render_yaw_offset, m.field_704_r, m.field_705_q, m.field_703_s, m.move_forward, m.move_strafing, m.random_yaw_velocity });
            try ints.appendSlice(gpa, &.{ m.health, @intFromBool(m.is_jumping), m.entity_age });
        }
        if (s.kind == 0) {
            const c = &s.creature;
            try ints.appendSlice(gpa, &.{ @intFromBool(c.has_attacked), if (c.path_to_entity) |p| p.path_index else -1, s.indexOf(c.player_to_attack) });
        } else if (s.slime) |m| {
            try floats.appendSlice(gpa, &.{ m.field_768_a, m.field_767_b });
            try ints.appendSlice(gpa, &.{ m.getSlimeSize(), m.slime_jump_delay });
        } else if (s.tnt) |t| {
            try ints.append(gpa, t.fuse);
        } else if (s.bolt) |l| {
            const a: u64 = @bitCast(l.field_27029_a);
            try ints.appendSlice(gpa, &.{ l.field_27028_b, l.field_27030_c, @bitCast(@as(u32, @truncate(a >> 32))), @bitCast(@as(u32, @truncate(a))) });
        }

        var float_buf: [32]f32 = undefined;
        const expected_floats = fixture.parseArray(f32, r.rets[first + 1], &float_buf);
        try std.testing.expectEqual(expected_floats.len, floats.items.len);
        for (floats.items, expected_floats, 0..) |actual, expected, i| {
            std.testing.expectEqual(bits32(expected), bits32(actual)) catch |err| {
                std.debug.print("float {d}\n", .{i});
                return err;
            };
        }
        var int_buf: [32]i32 = undefined;
        try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[first + 2], &int_buf), ints.items);
        try r.expectHashBytes(first + 3, fake.log.items);
        fake.log.clearRetainingCapacity();
    }
};

var scene: Scene = .{};

// The seed `new Random()` mixes is a multiple of this odd number; its inverse picks the multiple.
fn chooseUnseeded(seed: i64) void {
    const step: u64 = 1181783497276652981;
    var inverse: u64 = 1;
    for (0..6) |_| inverse *%= 2 -% step *% inverse;
    java.Random.unseeded_count.store(@as(u64, @bitCast(seed)) *% inverse, .monotonic);
}

test "creatures, flying mobs, slimes, primed TNT and lightning behave as in b1.7.3" {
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
    vtable.setBlockWithNotify = Fake.setBlockWithNotify;
    vtable.rayTraceBlocks_do = Fake.rayTrace;
    vtable.spawnParticle = Fake.spawnParticle;
    vtable.playSoundAtEntity = Fake.playSoundAtEntity;
    vtable.playSoundEffect = Fake.playSoundEffect;
    vtable.entityJoinedWorld = Fake.entityJoinedWorld;
    vtable.getEntitiesWithinAABBExcludingEntity = Fake.getEntities;
    var chunks: mc.IChunkProvider.VTable = undefined;
    chunks.chunkExists = Fake.chunkExists;
    chunks.provideChunk = Fake.provideChunk;
    var spawn: World.SpawnHooks.VTable = undefined;
    spawn.getClosestPlayer = Fake.getClosestPlayer;

    fake = .{ .world = .{ .rand = .init(0), .gpa = gpa } };
    defer fake.log.deinit(gpa);
    defer fake.world.colliding_bounding_boxes.deinit(gpa);
    fake.world.hooks = .{ .ptr = &fake, .vtable = &vtable };
    fake.world.spawn_hooks = .{ .ptr = &fake, .vtable = &spawn };
    fake.world.chunk_provider = .{ .ptr = &fake, .vtable = &chunks };
    fake.world.explosion_hook = Fake.explode;
    fake.world.path_hook = Fake.pathHook;
    fake.chunk = try mc.Chunk.init(gpa, &fake.world, 0, 0);
    defer fake.chunk.deinit();

    scene = .{};
    defer scene.clear();

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/EntityCreature.tsv"));
    var line: usize = 0;
    errdefer std.debug.print("record {d}, kind {d}\n", .{ line, scene.kind });
    while (it.next()) |rec| {
        line += 1;
        try cov.handled(gpa, &rec);
        const r = &rec;
        mc.AxisAlignedBB.clearBoundingBoxPool();
        if (r.is("new")) {
            scene.clear();
            fake.log.clearRetainingCapacity();
            fake.paths = 0;
            config = .{};
            scene.kind = r.arg(i32, 0);
            fake.salt = r.arg(i32, 1);
            fake.density = r.arg(i32, 2);
            fake.liquid = r.arg(i32, 3);
            fake.world.multiplayer_world = r.arg(bool, 4);
            fake.world.difficulty_setting = r.arg(i32, 5);
            fake.world.random_seed = r.arg(i64, 6);
            fake.world.field_27172_i = 0;
            java.Math.random_source = .init(r.arg(i64, 7));
            scene.seed = r.arg(i64, 8);
            scene.x = r.arg(f64, 9);
            scene.y = r.arg(f64, 10);
            scene.z = r.arg(f64, 11);
            var at_buf: [9]f64 = undefined;
            const at = fixture.parseArray(f64, r.args[12], &at_buf);

            const p = oop.cast(Entity, &scene.player);
            p.world_obj = &fake.world;
            p.pos_x = at[0];
            p.pos_y = at[1];
            p.pos_z = at[2];

            chooseUnseeded(scene.seed);
            switch (scene.kind) {
                0 => {
                    scene.creature.init(.creature, &fake.world);
                    // Some creatures keep the methods of the class itself.
                    scene.creature.test_hooks = if (r.arg(bool, 16)) null else &hooks;
                },
                1 => scene.flying.init(.flying, &fake.world),
                2 => scene.slime = Slime.init(&fake.world),
                3 => scene.tnt = if (r.arg(bool, 15)) Tnt.initAt(&fake.world, scene.x, scene.y, scene.z) else Tnt.initWorld(&fake.world),
                else => {},
            }
            if (scene.kind != 4 and !(scene.kind == 3 and r.arg(bool, 15))) {
                oop.virtual(Entity, "setPosition", scene.actor(), .{ scene.x, scene.y, scene.z });
            }
            Entity.init(&scene.rider, .plain, &fake.world);
            scene.rider.setPosition(at[3], at[4], at[5]);
            scene.other.init(.living, &fake.world);
            scene.other.base.rand = .init(scene.seed +% 1);
            scene.other.base.setPosition(at[6], at[7], at[8]);
            scene.live = true;
            fake.near_len = 0;
            if (r.arg(bool, 13)) {
                fake.near[fake.near_len] = &scene.rider;
                fake.near_len += 1;
            }
            if (r.arg(bool, 14)) {
                fake.near[fake.near_len] = &scene.other.base;
                fake.near_len += 1;
            }
            continue;
        }
        if (r.is("created")) {
            if (scene.kind == 4) {
                chooseUnseeded(scene.seed);
                scene.bolt = Bolt.init(&fake.world, scene.x, scene.y, scene.z);
            }
            try scene.state(r, 0);
            continue;
        }

        const e = scene.actor();
        if (r.is("onUpdate")) {
            oop.virtual(Entity, "onUpdate", e, .{});
            try scene.state(r, 0);
        } else if (r.is("place")) {
            oop.virtual(Entity, "setPosition", e, .{ r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2) });
            e.motion_x = r.arg(f64, 3);
            e.motion_y = r.arg(f64, 4);
            e.motion_z = r.arg(f64, 5);
            try scene.state(r, 0);
        } else if (r.is("player")) {
            const p = oop.cast(Entity, &scene.player);
            p.pos_x = r.arg(f64, 0);
            p.pos_y = r.arg(f64, 1);
            p.pos_z = r.arg(f64, 2);
            p.is_dead = r.arg(bool, 3);
            try scene.state(r, 0);
        } else if (r.is("writeEntityToNBT")) {
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            oop.virtual(Entity, "writeEntityToNBT", e, .{tag});
            var bytes: std.Io.Writer.Allocating = .init(gpa);
            defer bytes.deinit();
            try mc.NBTBase.writeTag(&tag.base, &bytes.writer);
            try r.expectHashBytes(0, bytes.written());
        } else if (r.is("updatePlayerActionState")) {
            oop.virtual(Living, "updatePlayerActionState", oop.cast(Living, e), .{});
            try scene.state(r, 0);
        } else if (r.is("config")) {
            config.find = r.arg(i32, 0);
            config.ceased = r.arg(bool, 1);
            config.sets = r.arg(bool, 2);
        } else if (r.is("setTarget")) {
            const who = r.arg(i32, 0);
            scene.creature.setTarget(if (who < 0) null else scene.known(who));
            try r.expect(i32, 0, scene.indexOf(scene.creature.getTarget()));
            try scene.state(r, 1);
        } else if (r.is("func_31026_E")) {
            scene.creature.updateWanderPath();
            try scene.state(r, 0);
        } else if (r.is("setPathToEntity")) {
            scene.creature.setPathToEntity(null);
            try scene.state(r, 0);
        } else if (r.is("riderDead")) {
            scene.rider.is_dead = r.arg(bool, 0);
        } else if (r.is("queries")) {
            try r.expect(bool, 0, oop.virtual(Living, "getCanSpawnHere", oop.cast(Living, e), .{}));
            try r.expect(bool, 1, scene.creature.hasPath());
            try scene.state(r, 2);
        } else if (r.is("moveEntityWithHeading")) {
            e.on_ground = r.arg(bool, 2);
            oop.virtual(Living, "moveEntityWithHeading", oop.cast(Living, e), .{ r.arg(f32, 0), r.arg(f32, 1) });
            try scene.state(r, 0);
        } else if (r.is("fall")) {
            oop.virtual(Entity, "fall", e, .{r.arg(f32, 0)});
            try scene.state(r, 0);
        } else if (r.is("isOnLadder")) {
            try r.expect(bool, 0, oop.virtual(Living, "isOnLadder", oop.cast(Living, e), .{}));
        } else if (r.is("setSlimeSize")) {
            scene.slime.?.setSlimeSize(r.arg(i32, 0));
            try scene.state(r, 0);
        } else if (r.is("readEntityFromNBT")) {
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            if (scene.kind == 2) {
                try tag.setInteger("Size", r.arg(i32, 0));
                try tag.setShort("Health", @intCast(r.arg(i32, 1)));
            } else {
                try tag.setByte("Fuse", @intCast(r.arg(i32, 0)));
            }
            oop.virtual(Entity, "readEntityFromNBT", e, .{tag});
            try scene.state(r, 0);
        } else if (r.is("setEntityDead")) {
            if (r.arg(bool, 0)) scene.slime.?.base.health = 0;
            oop.virtual(Entity, "setEntityDead", e, .{});
            try scene.state(r, 0);
            e.is_dead = false;
        } else if (r.is("onCollideWithPlayer")) {
            const p = oop.cast(Entity, &scene.player);
            p.pos_x = r.arg(f64, 0);
            p.pos_y = r.arg(f64, 1);
            p.pos_z = r.arg(f64, 2);
            config.accept = r.arg(bool, 3);
            // The Java probe overrides `attackEntityFrom` and `getEyeHeight`; a plain entity has both.
            p.kind = .plain;
            p.attack_hook = playerAttacked;
            oop.virtual(Entity, "onCollideWithPlayer", e, .{&scene.player});
            p.kind = .player;
            try scene.state(r, 0);
        } else if (r.is("getCanSpawnHere")) {
            var got: [80]u8 = undefined;
            for (&got) |*c| c.* = if (oop.virtual(Living, "getCanSpawnHere", oop.cast(Living, e), .{})) '1' else '0';
            try r.expect([]const u8, 0, &got);
            try scene.state(r, 1);
        } else if (r.is("constants")) {
            if (scene.slime) |s| {
                const m = &s.base;
                try r.expect([]const u8, 0, oop.virtual(Living, "getHurtSound", m, .{}).?);
                try r.expect([]const u8, 1, oop.virtual(Living, "getDeathSound", m, .{}).?);
                try r.expect(i32, 2, oop.virtual(Living, "getDropItemId", m, .{}));
                try r.expect(f32, 3, oop.virtual(Living, "getSoundVolume", m, .{}));
            } else {
                try r.expect(f32, 0, oop.virtual(Entity, "getShadowSize", e, .{}));
                try r.expect(bool, 1, oop.virtual(Entity, "canBeCollidedWith", e, .{}));
                try r.expect(bool, 2, oop.virtual(Entity, "canTriggerWalking", e, .{}));
            }
        } else if (r.is("fuse")) {
            scene.tnt.?.fuse = r.arg(i32, 0);
            e.is_dead = false;
            try scene.state(r, 0);
        } else if (r.is("isInRangeToRenderVec3D")) {
            try r.expect(bool, 0, oop.virtual(Entity, "isInRangeToRenderVec3D", e, .{Vec3D.createVector(0, 0, 0)}));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
