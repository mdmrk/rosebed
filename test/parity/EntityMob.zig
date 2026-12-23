const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Entity = mc.Entity;
const Living = mc.EntityLiving;
const World = mc.World;
const Block = mc.Block;
const Vec3D = mc.Vec3D;

const gpa = std.testing.allocator;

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

pub fn expectFloats(r: *const fixture.Record, i: usize, actual: []const f32) !void {
    var buf: [16]f32 = undefined;
    const expected = fixture.parseArray(f32, r.rets[i], &buf);
    try std.testing.expectEqual(expected.len, actual.len);
    for (actual, expected) |a, e| try std.testing.expectEqual(bits32(e), bits32(a));
}

pub fn expectInts(r: *const fixture.Record, i: usize, actual: []const i32) !void {
    var buf: [256]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[i], &buf), actual);
}

pub const Fake = struct {
    world: World,
    salt: i32 = 0,
    density: i32 = 1,
    log: std.ArrayList(u8) = .empty,
    near: [2]*Entity = undefined,
    near_len: usize = 0,
    listed: [2]*Entity = undefined,
    items: std.ArrayList(*mc.EntityItem) = .empty,
    fireballs: std.ArrayList(*mc.EntityFireball) = .empty,

    pub fn from(p: *anyopaque) *Fake {
        return @ptrCast(@alignCast(p));
    }

    pub fn print(self: *Fake, comptime format: []const u8, args: anytype) void {
        self.log.print(gpa, format, args) catch @panic("OOM");
    }

    pub fn hash(p: *anyopaque, x: i32, y: i32, z: i32, k: i32) i32 {
        return noise(x, y, z, from(p).salt +% k);
    }

    pub fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        if (y < 0 or y >= 128) return 0;
        const h = hash(p, x, y, z, 0);
        if (y < 64) {
            const n = @mod(h, 8);
            return if (n < 5) 2 else if (n == 5) 1 else if (n == 6) 9 else 0;
        }
        return if (@mod(h, from(p).density) == 0) 1 else 0;
    }
    pub fn getBlockMetadata(_: *anyopaque, _: i32, _: i32, _: i32) i32 {
        return 0;
    }
    pub fn checkChunksExist(_: *anyopaque, _: i32, _: i32, _: i32, _: i32, _: i32, _: i32) bool {
        return true;
    }
    pub fn canBlockBeRainedOn(_: *anyopaque, _: i32, _: i32, _: i32) bool {
        return false;
    }
    pub fn getLightBrightness(p: *anyopaque, x: i32, y: i32, z: i32) f32 {
        return @as(f32, @floatFromInt(java.int.iushr(hash(p, x, y, z, 1), 7) & 15)) / 15.0;
    }
    pub fn getBlockLightValue(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return @max(0, (java.int.iushr(hash(p, x, y, z, 2), 5) & 15) - from(p).world.skylight_subtracted);
    }
    pub fn getFullBlockLightValue(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return java.int.iushr(hash(p, x, y, z, 3), 5) & 15;
    }
    pub fn getSavedLightValue(p: *anyopaque, _: mc.EnumSkyBlock, x: i32, y: i32, z: i32) i32 {
        return java.int.iushr(hash(p, x, y, z, 4), 5) & 31;
    }
    pub fn rayTrace(p: *anyopaque, a: Vec3D, b: Vec3D, _: bool) ?mc.MovingObjectPosition {
        from(p).print("t {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ bits(a.x_coord), bits(a.y_coord), bits(a.z_coord), bits(b.x_coord), bits(b.y_coord), bits(b.z_coord) });
        const x = java.int.d2i(@floor(b.x_coord));
        const y = java.int.d2i(@floor(b.y_coord));
        const z = java.int.d2i(@floor(b.z_coord));
        if (@mod(hash(p, x, y, z, 5), 4) != 0) return null;
        return mc.MovingObjectPosition.initTile(x, y, z, 1, a);
    }
    pub fn spawnParticle(p: *anyopaque, name: []const u8, x: f64, y: f64, z: f64, dx: f64, dy: f64, dz: f64) void {
        from(p).print("p {s} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ name, bits(x), bits(y), bits(z), bits(dx), bits(dy), bits(dz) });
    }
    pub fn playSoundAtEntity(p: *anyopaque, _: *Entity, name: []const u8, volume: f32, pitch: f32) void {
        from(p).print("a {s} {x:0>8} {x:0>8};", .{ name, bits32(volume), bits32(pitch) });
    }
    pub fn getEntities(p: *anyopaque, skip: ?*Entity, _: *mc.AxisAlignedBB) []const *Entity {
        const w = from(p);
        var n: usize = 0;
        for (w.near[0..w.near_len]) |e| if (e != skip) {
            w.listed[n] = e;
            n += 1;
        };
        return w.listed[0..n];
    }
    pub fn joined(p: *anyopaque, e: *Entity) bool {
        const w = from(p);
        if (e.kind == .item) {
            const item = oop.cast(mc.EntityItem, e);
            w.items.append(gpa, item) catch @panic("OOM");
            w.print("j {d} {d} {d} {x:0>16} {x:0>16} {x:0>16};", .{ item.item.item_id, item.item.stack_size, item.item.getItemDamage(), bits(e.pos_x), bits(e.pos_y), bits(e.pos_z) });
        } else {
            w.fireballs.append(gpa, oop.cast(mc.EntityFireball, e)) catch @panic("OOM");
            w.print("f {} {x:0>16} {x:0>16} {x:0>16};", .{ e.kind == .fireball, bits(e.pos_x), bits(e.pos_y), bits(e.pos_z) });
        }
        return true;
    }
    pub fn chunkExists(_: *anyopaque, _: i32, _: i32) bool {
        return true;
    }

    pub fn drop(self: *Fake) void {
        for (self.items.items) |i| i.destroy();
        self.items.clearRetainingCapacity();
        for (self.fireballs.items) |f| f.destroy();
        self.fireballs.clearRetainingCapacity();
    }

    pub fn state(self: *Fake, r: *const fixture.Record, first: usize, living: *Living) !void {
        const e = &living.base;
        const b = e.bounding_box;
        try r.expectHashDoubles(first, &.{ e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z, b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z });
        try expectFloats(r, first + 1, &.{ e.rotation_yaw, e.rotation_pitch, living.render_yaw_offset });
        var floats: [8]f32 = undefined;
        var float_len: usize = 0;
        var ints: [16]i32 = undefined;
        ints[0..8].* = .{ living.health, living.hurt_time, living.death_time, living.attack_time, living.entity_age, @intFromBool(e.is_dead), @intFromBool(e.on_ground), e.fire };
        var int_len: usize = 8;
        switch (e.kind) {
            .chicken => {
                const c = oop.cast(mc.EntityChicken, e);
                floats[0..5].* = .{ c.field_752_b, c.dest_pos, c.field_757_d, c.field_756_e, c.field_755_h };
                float_len = 5;
                ints[8] = c.time_until_next_egg;
                int_len = 9;
            },
            .ghast => {
                const g = oop.cast(mc.EntityGhast, e);
                floats[0..3].* = .{ @floatCast(g.waypoint_x), @floatCast(g.waypoint_y), @floatCast(g.waypoint_z) };
                float_len = 3;
                ints[8..15].* = .{ g.course_change_cooldown, g.aggro_cooldown, g.prev_attack_counter, g.attack_counter, @intFromBool(g.targeted_entity != null), e.data_watcher.getWatchableObjectByte(16), @intFromBool(std.mem.eql(u8, living.texture.?, "/mob/ghast_fire.png")) };
                int_len = 15;
            },
            .sheep => {
                ints[8] = e.data_watcher.getWatchableObjectByte(16);
                int_len = 9;
            },
            else => {},
        }
        try expectFloats(r, first + 2, floats[0..float_len]);
        try expectInts(r, first + 3, ints[0..int_len]);
        try r.expectHashBytes(first + 4, self.log.items);
        self.log.clearRetainingCapacity();
    }
};

// The seed `new Random()` mixes is a multiple of this odd number; its inverse picks the multiple.
pub fn chooseUnseeded(seed: i64) void {
    const step: u64 = 1181783497276652981;
    var inverse: u64 = 1;
    for (0..6) |_| inverse *%= 2 -% step *% inverse;
    java.Random.unseeded_count.store(@as(u64, @bitCast(seed)) *% inverse, .monotonic);
}

fn destroy(e: *Entity) void {
    switch (e.kind) {
        .mob => oop.cast(mc.EntityMob, e).destroy(),
        .giant_zombie => oop.cast(mc.EntityGiantZombie, e).destroy(),
        .chicken => oop.cast(mc.EntityChicken, e).destroy(),
        .cow => oop.cast(mc.EntityCow, e).destroy(),
        .sheep => oop.cast(mc.EntitySheep, e).destroy(),
        .ghast => oop.cast(mc.EntityGhast, e).destroy(),
        else => unreachable,
    }
}

fn create(kind: i32, world: *World) *Living {
    return switch (kind) {
        0 => oop.cast(Living, mc.EntityMob.init(world)),
        1 => oop.cast(Living, mc.EntityGiantZombie.init(world)),
        2 => oop.cast(Living, mc.EntityChicken.init(world)),
        3 => oop.cast(Living, mc.EntityCow.init(world)),
        4 => oop.cast(Living, mc.EntitySheep.init(world)),
        else => oop.cast(Living, mc.EntityGhast.init(world)),
    };
}

fn setPosition(e: *Entity, x: f64, y: f64, z: f64) void {
    oop.virtual(Entity, "setPosition", e, .{ x, y, z });
}

test "monsters and animals behave as in b1.7.3" {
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
    mc.Item.itemsList[359] = null;
    var shears: mc.ItemShears = undefined;
    shears.init(103);
    const saved_unseeded = java.Random.unseeded_count.load(.monotonic);
    defer java.Random.unseeded_count.store(saved_unseeded, .monotonic);
    const saved_math = java.Math.random_source;
    defer java.Math.random_source = saved_math;

    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = Fake.getBlockId;
    vtable.getBlockMetadata = Fake.getBlockMetadata;
    vtable.checkChunksExist = Fake.checkChunksExist;
    vtable.canBlockBeRainedOn = Fake.canBlockBeRainedOn;
    vtable.getLightBrightness = Fake.getLightBrightness;
    vtable.getBlockLightValue = Fake.getBlockLightValue;
    vtable.getFullBlockLightValue = Fake.getFullBlockLightValue;
    vtable.getSavedLightValue = Fake.getSavedLightValue;
    vtable.rayTraceBlocks_do = Fake.rayTrace;
    vtable.spawnParticle = Fake.spawnParticle;
    vtable.playSoundAtEntity = Fake.playSoundAtEntity;
    vtable.entityJoinedWorld = Fake.joined;
    vtable.getEntitiesWithinAABBExcludingEntity = Fake.getEntities;
    var chunks: mc.IChunkProvider.VTable = undefined;
    chunks.chunkExists = Fake.chunkExists;

    var fake: Fake = .{ .world = .{ .rand = .init(0), .gpa = gpa } };
    const world = &fake.world;
    world.hooks = .{ .ptr = &fake, .vtable = &vtable };
    world.chunk_provider = .{ .ptr = &fake, .vtable = &chunks };

    var row: usize = 0;
    var player: mc.EntityPlayer = .{};
    var current: ?*Living = null;
    var other: ?*mc.EntityCow = null;
    defer {
        if (current) |c| destroy(&c.base);
        if (other) |o| o.destroy();
        fake.drop();
        fake.items.deinit(gpa);
        fake.fireballs.deinit(gpa);
        fake.log.deinit(gpa);
        world.colliding_bounding_boxes.deinit(gpa);
        world.player_entities.deinit(gpa);
    }

    var it = fixture.iter(@embedFile("fixtures/EntityMob.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        mc.AxisAlignedBB.clearBoundingBoxPool();
        if (r.is("fleeceColorTable")) {
            try expectFloats(r, 0, &mc.EntitySheep.fleeceColorTable[row]);
            row += 1;
        } else if (r.is("getRandomFleeceColor")) {
            var rand: java.Random = .init(r.arg(i64, 0));
            var colors: [200]i32 = undefined;
            for (&colors) |*c| c.* = mc.EntitySheep.getRandomFleeceColor(&rand);
            try expectInts(r, 0, &colors);
            try r.expect(i64, 1, rand.nextLong());
        } else if (r.is("new")) {
            if (current) |c| destroy(&c.base);
            if (other) |o| o.destroy();
            fake.drop();
            fake.log.clearRetainingCapacity();
            const kind = r.arg(i32, 0);
            fake.salt = r.arg(i32, 1);
            fake.density = r.arg(i32, 2);
            world.difficulty_setting = r.arg(i32, 3);
            world.multiplayer_world = r.arg(bool, 4);
            java.Math.random_source = .init(r.arg(i64, 6));
            chooseUnseeded(r.arg(i64, 5));
            const e = create(kind, world);
            current = e;
            if (kind != 2) e.base.rand = .init(r.arg(i64, 5));
            e.base.setLocationAndAngles(r.arg(f64, 7), r.arg(f64, 8), r.arg(f64, 9), r.arg(f32, 10), 0.0);
            other = mc.EntityCow.init(world);
            const o = oop.cast(Entity, other.?);
            o.rand = .init(r.arg(i64, 5) +% 1);
            o.setLocationAndAngles(r.arg(f64, 11), r.arg(f64, 8), r.arg(f64, 12), 0.0, 0.0);
            fake.near[0] = o;
            fake.near_len = @intFromBool(r.arg(bool, 13));
            player = .{};
            player.base.base.world_obj = world;
            player.base.base.width = 0.0;
            player.base.base.height = 1.8;
            world.player_entities.clearRetainingCapacity();
            try world.player_entities.append(gpa, &player);
        } else if (r.is("created")) {
            try fake.state(r, 0, current.?);
        } else if (r.is("constants")) {
            const living = current.?;
            const e = &living.base;
            try expectFloats(r, 0, &.{ e.width, e.height, e.y_offset, living.move_speed, oop.virtual(Living, "getSoundVolume", living, .{}) });
            const strength: i32 = switch (e.kind) {
                .mob, .giant_zombie => oop.cast(mc.EntityMob, e).attack_strength,
                else => 0,
            };
            try expectInts(r, 1, &.{
                @intFromBool(e.is_immune_to_fire),
                oop.virtual(Living, "getDropItemId", living, .{}),
                oop.virtual(Living, "getTalkInterval", living, .{}),
                @intFromBool(oop.virtual(Living, "canBreatheUnderwater", living, .{})),
                oop.virtual(Living, "getMaxSpawnedInChunk", living, .{}),
                strength,
            });
            try std.testing.expectEqualStrings(r.ret([]const u8, 2), living.texture.?);
            try std.testing.expectEqualStrings(r.ret([]const u8, 3), oop.virtual(Living, "getLivingSound", living, .{}) orelse "null");
            try std.testing.expectEqualStrings(r.ret([]const u8, 4), oop.virtual(Living, "getHurtSound", living, .{}) orelse "null");
            try std.testing.expectEqualStrings(r.ret([]const u8, 5), oop.virtual(Living, "getDeathSound", living, .{}) orelse "null");
        } else if (r.is("getBlockPathWeight")) {
            const creature = oop.cast(mc.EntityCreature, &current.?.base);
            try r.expect(f32, 0, oop.virtual(mc.EntityCreature, "getBlockPathWeight", creature, .{ r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2) }));
        } else if (r.is("getCanSpawnHere")) {
            const living = current.?;
            world.raining_strength = r.arg(f32, 3);
            world.prev_raining_strength = r.arg(f32, 3);
            world.thundering_strength = r.arg(f32, 4);
            world.prev_thundering_strength = r.arg(f32, 4);
            world.skylight_subtracted = r.arg(i32, 5);
            setPosition(&living.base, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            try r.expect(bool, 0, oop.virtual(Living, "getCanSpawnHere", living, .{}));
            try r.expect(i32, 1, world.skylight_subtracted);
            try r.expect(i32, 2, living.base.rand.nextInt());
        } else if (r.is("water")) {
            var water: mc.EntityWaterMob = .{};
            water.init(.creature, world);
            defer water.base.deinit();
            water.base.base.base.setPosition(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            try r.expect(bool, 0, water.getCanSpawnHere());
            try r.expect(i32, 1, water.getTalkInterval());
            try r.expect(bool, 2, water.canBreatheUnderwater());
        } else if (r.is("placed")) {
            const living = current.?;
            world.skylight_subtracted = 0;
            setPosition(&living.base, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            fake.log.clearRetainingCapacity();
            if (living.base.kind != .ghast) living.is_multiplayer_entity = true;
            try fake.state(r, 0, living);
        } else if (r.is("reload")) {
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            oop.virtual(Entity, "writeEntityToNBT", &current.?.base, .{tag});
            oop.virtual(Entity, "readEntityFromNBT", &current.?.base, .{tag});
            try fake.state(r, 0, current.?);
        } else if (r.is("waterNBT")) {
            var water: mc.EntityWaterMob = .{};
            water.init(.creature, world);
            defer water.base.deinit();
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            water.writeEntityToNBT(tag);
            water.readEntityFromNBT(tag);
            var bytes: std.Io.Writer.Allocating = .init(gpa);
            defer bytes.deinit();
            try mc.NBTBase.writeTag(&tag.base, &bytes.writer);
            try r.expectHashBytes(0, bytes.written());
            try r.expect(i32, 1, water.base.base.health);
        } else if (r.is("revive")) {
            const living = current.?;
            living.health = 10;
            living.base.is_dead = false;
            living.death_time = 0;
            setPosition(&player.base.base, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            player.base.base.is_dead = false;
            try fake.state(r, 0, living);
        } else if (r.is("onUpdate")) {
            const living = current.?;
            setPosition(&player.base.base, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            player.base.base.is_dead = r.arg(bool, 3);
            oop.virtual(Entity, "onUpdate", &living.base, .{});
            try fake.state(r, 0, living);
        } else if (r.is("shove")) {
            const living = current.?;
            living.base.motion_x = r.arg(f64, 0);
            living.base.motion_y = r.arg(f64, 1);
            living.base.motion_z = r.arg(f64, 2);
            living.base.on_ground = r.arg(bool, 3);
            if (living.base.kind == .chicken) oop.cast(mc.EntityChicken, &living.base).time_until_next_egg = r.arg(i32, 4);
            try fake.state(r, 0, living);
        } else if (r.is("attackEntityFrom")) {
            const living = current.?;
            const e = &living.base;
            const o = oop.cast(Entity, other.?);
            const who = r.arg(i32, 0);
            const riding = r.arg(i32, 2);
            e.hearts_life = 0;
            const by: ?*Entity = if (who == 0) null else if (who == 1) e else o;
            e.riding_entity = if (riding == 1) o else null;
            e.ridden_by_entity = if (riding == 2) o else null;
            const hit = oop.virtual(Entity, "attackEntityFrom", e, .{ by, r.arg(i32, 1) });
            e.riding_entity = null;
            e.ridden_by_entity = null;
            try r.expect(bool, 0, hit);
            const target: ?*Entity = switch (e.kind) {
                .mob, .giant_zombie => oop.cast(mc.EntityCreature, e).player_to_attack,
                else => null,
            };
            try r.expect(i32, 1, if (target == null) 0 else if (target == o) 2 else 3);
            try fake.state(r, 2, living);
        } else if (r.is("attackEntity")) {
            const living = current.?;
            const e = &living.base;
            const o = oop.cast(Living, other.?);
            living.attack_time = r.arg(i32, 2);
            o.base.hearts_life = 0;
            o.health = 10;
            setPosition(&o.base, e.pos_x, e.pos_y + r.arg(f64, 1), e.pos_z);
            oop.virtual(mc.EntityCreature, "attackEntity", oop.cast(mc.EntityCreature, e), .{ &o.base, r.arg(f32, 0) });
            try r.expect(i32, 0, o.health);
            try fake.state(r, 1, living);
        } else if (r.is("findPlayerToAttack")) {
            const living = current.?;
            setPosition(&player.base.base, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            player.base.base.is_dead = false;
            const found = oop.virtual(mc.EntityCreature, "findPlayerToAttack", oop.cast(mc.EntityCreature, &living.base), .{});
            try r.expect(bool, 0, found == oop.cast(Entity, &player));
            try fake.state(r, 1, living);
        } else if (r.is("wool")) {
            const sheep = oop.cast(mc.EntitySheep, &current.?.base);
            sheep.setFleeceColor(r.arg(i32, 0));
            sheep.setSheared(r.arg(bool, 1));
            try r.expect(i32, 0, sheep.getFleeceColor());
            try r.expect(bool, 1, sheep.getSheared());
            try fake.state(r, 2, current.?);
        } else if (r.is("writeEntityToNBT")) {
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            oop.virtual(Entity, "writeEntityToNBT", &current.?.base, .{tag});
            var bytes: std.Io.Writer.Allocating = .init(gpa);
            defer bytes.deinit();
            try mc.NBTBase.writeTag(&tag.base, &bytes.writer);
            try r.expectHashBytes(0, bytes.written());
        } else if (r.is("readEntityFromNBT")) {
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            oop.virtual(Entity, "writeEntityToNBT", &current.?.base, .{tag});
            try tag.setBoolean("Sheared", r.arg(bool, 0));
            try tag.setByte("Color", @intCast(r.arg(i32, 1)));
            oop.virtual(Entity, "readEntityFromNBT", &current.?.base, .{tag});
            try fake.state(r, 0, current.?);
        } else if (r.is("dropFewItems")) {
            oop.virtual(Living, "dropFewItems", current.?, .{});
            try fake.state(r, 0, current.?);
        } else if (r.is("shear")) {
            var held: mc.ItemStack = .init(if (r.arg(bool, 0)) 359 else 280, 1, 0);
            player.inventory.main_inventory[0] = &held;
            defer player.inventory.main_inventory[0] = null;
            const first = fake.items.items.len;
            try r.expect(bool, 0, oop.virtual(Entity, "interact", &current.?.base, .{&player}));
            try r.expect(i32, 1, held.getItemDamage());
            var motion: [32]f64 = undefined;
            var n: usize = 0;
            for (fake.items.items[first..]) |item| {
                const e = oop.cast(Entity, item);
                motion[n..][0..3].* = .{ e.motion_x, e.motion_y, e.motion_z };
                n += 3;
            }
            try r.expectHashDoubles(2, motion[0..n]);
            try fake.state(r, 3, current.?);
        } else if (r.is("milk")) {
            const id = r.arg(i32, 0);
            var held: mc.ItemStack = .init(id, 1, 0);
            player.inventory.main_inventory[0] = if (id == 0) null else &held;
            defer player.inventory.main_inventory[0] = null;
            try r.expect(bool, 0, oop.virtual(Entity, "interact", &current.?.base, .{&player}));
            const now = player.inventory.main_inventory[0];
            try r.expect(i32, 1, if (now) |s| s.item_id else 0);
            try r.expect(i32, 2, if (now) |s| s.stack_size else 0);
            if (now) |s| if (s != &held) std.heap.smp_allocator.destroy(s);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
