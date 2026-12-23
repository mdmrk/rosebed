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
const Wolf = mc.EntityWolf;
const Vec3D = mc.Vec3D;

const gpa = std.testing.allocator;

const names = [_][]const u8{ "Steve", "steve", "Alex", "" };
const items = [_]i32{ 0, 352, 319, 320, 297, 280 };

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

fn expectFloats(r: *const fixture.Record, i: usize, actual: []const f32) !void {
    var buf: [16]f32 = undefined;
    const expected = fixture.parseArray(f32, r.rets[i], &buf);
    try std.testing.expectEqual(expected.len, actual.len);
    for (actual, expected) |a, e| try std.testing.expectEqual(bits32(e), bits32(a));
}

fn expectInts(r: *const fixture.Record, i: usize, actual: []const i32) !void {
    var buf: [64]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[i], &buf), actual);
}

const Scene = struct {
    wolf: *Wolf,
    sheep: *mc.EntitySheep,
    mate: *Wolf,
    arrow: *mc.EntityArrow,
    player: mc.EntityPlayer = .{},

    fn known(self: *Scene, i: i32) ?*Entity {
        return switch (i) {
            0 => null,
            1 => oop.cast(Entity, self.wolf),
            2 => oop.cast(Entity, &self.player),
            3 => oop.cast(Entity, self.sheep),
            4 => oop.cast(Entity, self.mate),
            else => oop.cast(Entity, self.arrow),
        };
    }

    fn index(self: *Scene, e: ?*const Entity) i32 {
        var i: i32 = 0;
        while (i < 6) : (i += 1) {
            if (self.known(i) == @as(?*Entity, @constCast(e))) return i;
        }
        unreachable;
    }
};

const Fake = struct {
    world: World,
    salt: i32 = 0,
    density: i32 = 1,
    rain: bool = false,
    paths: i32 = 0,
    log: std.ArrayList(u8) = .empty,
    scene: ?Scene = null,
    near: bool = false,
    listed: [1]*Entity = undefined,
    chunk: *mc.Chunk = undefined,
    bare: *mc.Chunk = undefined,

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
        if (y < 0 or y >= 128) return 0;
        const h = hash(p, x, y, z);
        if (y < 64) {
            const n = @mod(h, 16);
            return if (n < 11) 2 else if (n < 13) 1 else if (n < 15) 9 else 0;
        }
        return if (@mod(h, from(p).density) == 0) 1 else 0;
    }
    fn getBlockMetadata(_: *anyopaque, _: i32, _: i32, _: i32) i32 {
        return 0;
    }
    fn checkChunksExist(_: *anyopaque, _: i32, _: i32, _: i32, _: i32, _: i32, _: i32) bool {
        return true;
    }
    fn canBlockBeRainedOn(p: *anyopaque, _: i32, _: i32, _: i32) bool {
        return from(p).rain;
    }
    fn getLightBrightness(p: *anyopaque, x: i32, y: i32, z: i32) f32 {
        return @as(f32, @floatFromInt(java.int.iushr(hash(p, x, y, z), 7) & 15)) / 15.0;
    }
    fn rayTrace(p: *anyopaque, a: Vec3D, b: Vec3D, _: bool) ?mc.MovingObjectPosition {
        from(p).print("t {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ bits(a.x_coord), bits(a.y_coord), bits(a.z_coord), bits(b.x_coord), bits(b.y_coord), bits(b.z_coord) });
        const x = java.int.d2i(@floor(b.x_coord));
        const y = java.int.d2i(@floor(b.y_coord));
        const z = java.int.d2i(@floor(b.z_coord));
        if (@mod(hash(p, x, y, z) >> 11, 4) != 0) return null;
        return mc.MovingObjectPosition.initTile(x, y, z, 1, a);
    }
    fn spawnParticle(p: *anyopaque, name: []const u8, x: f64, y: f64, z: f64, dx: f64, dy: f64, dz: f64) void {
        from(p).print("p {s} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ name, bits(x), bits(y), bits(z), bits(dx), bits(dy), bits(dz) });
    }
    fn playSoundAtEntity(p: *anyopaque, e: *Entity, name: []const u8, volume: f32, pitch: f32) void {
        const w = from(p);
        w.print("a {d} {s} {x:0>8} {x:0>8};", .{ w.scene.?.index(e), name, bits32(volume), bits32(pitch) });
    }
    fn getEntities(p: *anyopaque, skip: ?*Entity, _: *mc.AxisAlignedBB) []const *Entity {
        const w = from(p);
        const sheep = oop.cast(Entity, w.scene.?.sheep);
        if (!w.near or skip == sheep) return &.{};
        w.listed[0] = sheep;
        return &w.listed;
    }
    fn joined(p: *anyopaque, e: *Entity) bool {
        const item = oop.cast(mc.EntityItem, e);
        from(p).print("j {d};", .{item.item.item_id});
        item.destroy();
        return true;
    }

    fn chunkExists(_: *anyopaque, _: i32, _: i32) bool {
        return true;
    }
    // Only the wolf's chunk lists the entities, and every query box holds the wolf.
    fn provideChunk(p: *anyopaque, _: std.mem.Allocator, x: i32, z: i32) anyerror!*mc.Chunk {
        const w = from(p);
        const e = oop.cast(Entity, w.scene.?.wolf);
        const home = x == java.int.d2i(@floor(e.pos_x)) >> 4 and z == java.int.d2i(@floor(e.pos_z)) >> 4;
        const chunk = if (home) w.chunk else w.bare;
        chunk.x_position = x;
        chunk.z_position = z;
        return chunk;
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
            self.print("P {d} {x:0>8};", .{ self.scene.?.index(t), bits32(range) });
        } else {
            self.print("Q {d} {d} {d} {x:0>8};", .{ x, y, z, bits32(range) });
        }
        return self.path(e);
    }

    fn state(self: *Fake, r: *const fixture.Record, first: usize) !void {
        const s = &self.scene.?;
        const wolf = s.wolf;
        const creature = oop.cast(Creature, wolf);
        const living = oop.cast(Living, wolf);
        const e = oop.cast(Entity, wolf);
        const mate = oop.cast(Creature, s.mate);
        const b = e.bounding_box;
        try r.expectHashDoubles(first, &.{ e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z, b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z });
        try expectFloats(r, first + 1, &.{
            e.rotation_yaw,               e.rotation_pitch,                 living.render_yaw_offset,
            e.fall_distance,              wolf.field_25048_b,               wolf.field_25054_c,
            wolf.time_wolf_is_shaking,    wolf.prev_time_wolf_is_shaking,   living.move_forward,
            living.move_strafing,         wolf.getShadingWhileShaking(0.3), wolf.getShakeAngle(0.7, -0.1),
            wolf.getInterestedAngle(0.6), wolf.setTailRotation(),
        });
        try expectInts(r, first + 2, &.{
            living.health,
            living.hurt_time,
            living.death_time,
            living.attack_time,
            living.entity_age,
            @intFromBool(e.is_dead),
            @intFromBool(e.on_ground),
            e.fire,
            e.air,
            @intFromBool(wolf.looks_with_interest),
            @intFromBool(wolf.getWolfShaking()),
            @intFromBool(wolf.field_25052_g),
            living.num_ticks_to_chase_target,
            s.index(living.current_target),
            s.index(creature.player_to_attack),
            e.data_watcher.getWatchableObjectByte(16),
            e.data_watcher.getWatchableObjectInt(18),
            @intFromBool(creature.path_to_entity != null),
            if (creature.path_to_entity) |p| p.path_index else -1,
            @intFromBool(living.is_jumping),
            @intFromBool(creature.has_attacked),
            @intFromBool(e.in_water),
            oop.cast(Entity, s.mate).data_watcher.getWatchableObjectByte(16),
            s.index(mate.player_to_attack),
            oop.cast(Living, s.sheep).health,
        });
        self.print("o {s} {s};", .{ wolf.getWolfOwner(), oop.virtual(Entity, "getEntityTexture", e, .{}).? });
        try r.expectHashBytes(first + 3, self.log.items);
        self.log.clearRetainingCapacity();
    }

    fn drop(self: *Fake) void {
        for (&self.chunk.entities) |*list| list.clearRetainingCapacity();
        if (self.scene) |s| {
            s.wolf.destroy();
            s.mate.destroy();
            s.sheep.destroy();
            s.arrow.destroy();
        }
        self.scene = null;
    }
};

fn setPosition(e: *Entity, x: f64, y: f64, z: f64) void {
    oop.virtual(Entity, "setPosition", e, .{ x, y, z });
}

fn update(fake: *Fake, r: *const fixture.Record) !void {
    const s = &fake.scene.?;
    const e = oop.cast(Entity, s.wolf);
    const player = oop.cast(Entity, &s.player);
    setPosition(player, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
    player.is_dead = r.arg(bool, 3);
    fake.rain = r.arg(bool, 4);
    oop.cast(Living, s.wolf).is_multiplayer_entity = r.arg(bool, 5);
    const item = items[@intCast(r.arg(i32, 6))];
    s.player.username = names[@intCast(r.arg(i32, 7))];
    var held: mc.ItemStack = .init(item, 1, 0);
    s.player.inventory.main_inventory[0] = if (item == 0) null else &held;
    defer s.player.inventory.main_inventory[0] = null;
    oop.cast(Entity, s.sheep).hearts_life = 0;
    oop.virtual(Entity, "onUpdate", e, .{});
    try fake.state(r, 0);
    player.is_dead = false;
}

test "wolves behave as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();
    const saved_items = mc.Item.itemsList;
    defer mc.Item.itemsList = saved_items;
    mc.Item.itemsList = @splat(null);
    var pork: mc.ItemFood = undefined;
    pork.init(63, 3, true);
    var cooked: mc.ItemFood = undefined;
    cooked.init(64, 8, true);
    var bread: mc.ItemFood = undefined;
    bread.init(41, 5, false);
    var bone: mc.Item = undefined;
    bone.init(.plain, 96);
    var stick: mc.Item = undefined;
    stick.init(.plain, 24);
    const saved_math = java.Math.random_source;
    defer java.Math.random_source = saved_math;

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
    chunks.provideChunk = Fake.provideChunk;

    var fake: Fake = .{ .world = .{ .rand = .init(0), .gpa = gpa } };
    const world = &fake.world;
    world.hooks = .{ .ptr = &fake, .vtable = &vtable };
    world.chunk_provider = .{ .ptr = &fake, .vtable = &chunks };
    world.path_hook = Fake.pathHook;
    fake.chunk = try mc.Chunk.init(gpa, world, 0, 0);
    fake.bare = try mc.Chunk.init(gpa, world, 0, 0);
    defer {
        fake.drop();
        fake.chunk.deinit();
        fake.bare.deinit();
        fake.log.deinit(gpa);
        world.colliding_bounding_boxes.deinit(gpa);
        world.player_entities.deinit(gpa);
    }

    var spawn: [3]f64 = undefined;

    var it = fixture.iter(@embedFile("fixtures/EntityWolf.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        mc.AxisAlignedBB.clearBoundingBoxPool();
        if (r.is("new")) {
            fake.drop();
            fake.log.clearRetainingCapacity();
            fake.salt = r.arg(i32, 0);
            fake.density = r.arg(i32, 1);
            fake.rain = false;
            fake.paths = 0;
            fake.near = r.arg(bool, 13);
            world.multiplayer_world = false;
            world.rand = .init(r.arg(i64, 4));
            java.Math.random_source = .init(r.arg(i64, 3));
            const wolf = Wolf.init(world);
            const sheep = mc.EntitySheep.init(world);
            const mate = Wolf.init(world);
            fake.scene = .{ .wolf = wolf, .sheep = sheep, .mate = mate, .arrow = mc.EntityArrow.initWorld(world) };
            const s = &fake.scene.?;
            const seed = r.arg(i64, 2);
            const e = oop.cast(Entity, wolf);
            e.rand = .init(seed);
            oop.cast(Entity, sheep).rand = .init(seed +% 1);
            oop.cast(Entity, mate).rand = .init(seed +% 2);
            spawn = .{ r.arg(f64, 5), r.arg(f64, 6), r.arg(f64, 7) };
            e.setLocationAndAngles(spawn[0], spawn[1], spawn[2], r.arg(f32, 8), 0.0);
            oop.cast(Entity, sheep).setLocationAndAngles(r.arg(f64, 9), spawn[1], r.arg(f64, 10), 0.0, 0.0);
            oop.cast(Entity, mate).setLocationAndAngles(r.arg(f64, 11), spawn[1], r.arg(f64, 12), 0.0, 0.0);
            oop.cast(Living, sheep).health = 100000;
            const player = oop.cast(Entity, &s.player);
            player.world_obj = world;
            s.player.username = names[0];
            // Invulnerable to weak hits, as the Java probe player is to all.
            player.hearts_life = 1000;
            oop.cast(Living, &s.player).field_9346_af = 1000;
            world.player_entities.clearRetainingCapacity();
            try world.player_entities.append(gpa, &s.player);
            for ([_]i32{ 1, 3, 4 }) |i| try fake.chunk.entities[4].append(gpa, s.known(i).?);
        } else if (r.is("created")) {
            try fake.state(r, 0);
        } else if (r.is("constants")) {
            const wolf = fake.scene.?.wolf;
            const living = oop.cast(Living, wolf);
            const e = oop.cast(Entity, wolf);
            try expectFloats(r, 0, &.{ e.width, e.height, e.y_offset, living.move_speed, oop.virtual(Living, "getSoundVolume", living, .{}), oop.virtual(Entity, "getEyeHeight", e, .{}) });
            try expectInts(r, 1, &.{
                oop.virtual(Living, "getDropItemId", living, .{}),
                oop.virtual(Living, "getTalkInterval", living, .{}),
                oop.virtual(Living, "getMaxSpawnedInChunk", living, .{}),
                @intFromBool(oop.virtual(Entity, "canTriggerWalking", e, .{})),
                @intFromBool(oop.virtual(Living, "canDespawn", living, .{})),
            });
            try std.testing.expectEqualStrings(r.ret([]const u8, 2), oop.virtual(Living, "getHurtSound", living, .{}).?);
            try std.testing.expectEqualStrings(r.ret([]const u8, 3), oop.virtual(Living, "getDeathSound", living, .{}).?);
        } else if (r.is("onUpdate")) {
            try update(&fake, r);
        } else if (r.is("attackEntityFrom")) {
            const s = &fake.scene.?;
            const e = oop.cast(Entity, s.wolf);
            const player = oop.cast(Entity, &s.player);
            const arrow = oop.cast(Entity, s.arrow);
            setPosition(player, r.arg(f64, 3), r.arg(f64, 4), r.arg(f64, 5));
            setPosition(arrow, r.arg(f64, 3), r.arg(f64, 4), r.arg(f64, 5));
            s.arrow.owner = if (r.arg(bool, 2)) oop.cast(Living, &s.player) else null;
            e.hearts_life = 0;
            player.is_dead = false;
            try r.expect(bool, 0, oop.virtual(Entity, "attackEntityFrom", e, .{ s.known(r.arg(i32, 0)), r.arg(i32, 1) }));
            try fake.state(r, 1);
        } else if (r.is("attackEntity")) {
            const s = &fake.scene.?;
            const e = oop.cast(Entity, s.wolf);
            const t = s.known(r.arg(i32, 0)).?;
            const old = .{ t.pos_x, t.pos_y, t.pos_z };
            setPosition(t, e.pos_x + 0.5, e.pos_y + r.arg(f64, 2), e.pos_z - 0.25);
            oop.cast(Living, s.wolf).attack_time = r.arg(i32, 3);
            e.on_ground = r.arg(bool, 4);
            oop.cast(Entity, s.sheep).hearts_life = 0;
            oop.virtual(Creature, "attackEntity", oop.cast(Creature, s.wolf), .{ t, r.arg(f32, 1) });
            try fake.state(r, 0);
            setPosition(t, old[0], old[1], old[2]);
        } else if (r.is("interact")) {
            const s = &fake.scene.?;
            const item = r.arg(i32, 0);
            var held: mc.ItemStack = .init(item, r.arg(i32, 1), 0);
            s.player.inventory.main_inventory[0] = if (item == 0) null else &held;
            defer s.player.inventory.main_inventory[0] = null;
            s.player.username = names[@intCast(r.arg(i32, 2))];
            try r.expect(bool, 0, oop.virtual(Entity, "interact", oop.cast(Entity, s.wolf), .{&s.player}));
            try r.expect(i32, 1, if (item == 0) 0 else held.stack_size);
            try r.expect(bool, 2, s.player.inventory.main_inventory[0] == null);
            try fake.state(r, 3);
        } else if (r.is("flags")) {
            const wolf = fake.scene.?.wolf;
            wolf.setWolfTamed(r.arg(bool, 0));
            wolf.setWolfAngry(r.arg(bool, 1));
            wolf.setWolfSitting(r.arg(bool, 2));
            wolf.setWolfOwner(names[@intCast(r.arg(i32, 3))]);
            oop.cast(Living, wolf).health = r.arg(i32, 4);
            oop.cast(Living, wolf).entity_age = r.arg(i32, 5);
            world.multiplayer_world = r.arg(bool, 6);
            try fake.state(r, 0);
        } else if (r.is("writeEntityToNBT")) {
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            oop.virtual(Entity, "writeEntityToNBT", oop.cast(Entity, fake.scene.?.wolf), .{tag});
            var bytes: std.Io.Writer.Allocating = .init(gpa);
            defer bytes.deinit();
            try mc.NBTBase.writeTag(&tag.base, &bytes.writer);
            try r.expectHashBytes(0, bytes.written());
        } else if (r.is("readEntityFromNBT")) {
            const e = oop.cast(Entity, fake.scene.?.wolf);
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            oop.virtual(Entity, "writeEntityToNBT", e, .{tag});
            try tag.setBoolean("Angry", r.arg(bool, 0));
            try tag.setBoolean("Sitting", r.arg(bool, 1));
            try tag.setString("Owner", names[@intCast(r.arg(i32, 2))]);
            oop.virtual(Entity, "readEntityFromNBT", e, .{tag});
            try fake.state(r, 0);
        } else if (r.is("handleHealthUpdate")) {
            const wolf = fake.scene.?.wolf;
            const living = oop.cast(Living, wolf);
            const health = living.health;
            oop.virtual(Entity, "handleHealthUpdate", oop.cast(Entity, wolf), .{@as(i8, @intCast(r.arg(i32, 0)))});
            try fake.state(r, 0);
            living.health = health;
            oop.cast(Entity, wolf).is_dead = false;
        } else if (r.is("getPathOrWalkableBlock")) {
            const s = &fake.scene.?;
            const player = oop.cast(Entity, &s.player);
            setPosition(player, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            s.wolf.getPathOrWalkableBlock(player, r.arg(f32, 3));
            try fake.state(r, 0);
        } else if (r.is("probe")) {
            const wolf = fake.scene.?.wolf;
            const living = oop.cast(Living, wolf);
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), oop.virtual(Living, "getLivingSound", living, .{}).?);
            try r.expect(bool, 1, oop.virtual(Living, "canDespawn", living, .{}));
            try r.expect(bool, 2, oop.virtual(Creature, "isMovementCeased", oop.cast(Creature, wolf), .{}));
            try r.expect(i32, 3, oop.virtual(Living, "getVerticalFaceSpeed", living, .{}));
        } else if (r.is("findPlayerToAttack")) {
            const s = &fake.scene.?;
            const player = oop.cast(Entity, &s.player);
            setPosition(player, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            const found = oop.virtual(Creature, "findPlayerToAttack", oop.cast(Creature, s.wolf), .{});
            try r.expect(bool, 0, found == player);
        } else if (r.is("target")) {
            const s = &fake.scene.?;
            oop.cast(Creature, s.wolf).player_to_attack = s.known(r.arg(i32, 0));
            oop.cast(Living, s.wolf).current_target = s.known(r.arg(i32, 1));
            oop.cast(Living, s.wolf).num_ticks_to_chase_target = r.arg(i32, 2);
            try fake.state(r, 0);
        } else if (r.is("revive")) {
            const living = oop.cast(Living, fake.scene.?.wolf);
            living.health = r.arg(i32, 0);
            living.base.is_dead = false;
            living.death_time = 0;
            setPosition(&living.base, spawn[0], spawn[1], spawn[2]);
            try fake.state(r, 0);
        } else if (r.is("shove")) {
            const e = oop.cast(Entity, fake.scene.?.wolf);
            e.motion_x = r.arg(f64, 0);
            e.motion_y = r.arg(f64, 1);
            e.motion_z = r.arg(f64, 2);
            e.on_ground = r.arg(bool, 3);
            try fake.state(r, 0);
        } else if (r.is("soak")) {
            const wolf = fake.scene.?.wolf;
            const living = oop.cast(Living, wolf);
            living.health = 20;
            living.base.is_dead = false;
            living.death_time = 0;
            setPosition(&living.base, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            world.multiplayer_world = false;
            wolf.setWolfTamed(true);
            wolf.setWolfAngry(false);
            wolf.setWolfSitting(true);
            wolf.setWolfOwner(names[0]);
            oop.cast(Creature, wolf).player_to_attack = null;
            living.current_target = null;
            oop.cast(Creature, wolf).setPathToEntity(null);
            try fake.state(r, 0);
            // The records that follow are the updates of a wolf healed and, every seventh, sat.
            var k: usize = 0;
            while (k < 60) : (k += 1) {
                var next = it.next().?;
                try cov.handled(gpa, &next);
                mc.AxisAlignedBB.clearBoundingBoxPool();
                living.health = 20;
                if (k % 7 == 0) wolf.setWolfSitting(true);
                try update(&fake, &next);
            }
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
