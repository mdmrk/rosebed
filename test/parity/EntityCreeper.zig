const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const mob = @import("EntityMob.zig");
const fixture = @import("fixture.zig");

const oop = java.oop;
const Entity = mc.Entity;
const Living = mc.EntityLiving;
const Creature = mc.EntityCreature;
const World = mc.World;
const Block = mc.Block;
const Fake = mob.Fake;

const gpa = std.testing.allocator;

// The entities that are not items which join the world.
var joined_others: std.ArrayList(*Entity) = .empty;
var new_arrow: ?*mc.EntityArrow = null;
var arrow_seed: i64 = 0;

fn joined(p: *anyopaque, e: *Entity) bool {
    if (e.kind == .item) return Fake.joined(p, e);
    if (e.kind == .arrow) {
        e.rand = .init(arrow_seed);
        new_arrow = oop.cast(mc.EntityArrow, e);
    }
    joined_others.append(gpa, e) catch @panic("OOM");
    Fake.from(p).print("f false {x:0>16} {x:0>16} {x:0>16};", .{ @as(u64, @bitCast(e.pos_x)), @as(u64, @bitCast(e.pos_y)), @as(u64, @bitCast(e.pos_z)) });
    return true;
}

fn canBlockSeeTheSky(p: *anyopaque, x: i32, y: i32, z: i32) bool {
    return (java.int.iushr(Fake.hash(p, x, y, z, 6), 3) & 1) != 0;
}

fn explode(world: *World, _: ?*Entity, x: f64, y: f64, z: f64, size: f32, _: bool) void {
    const fake: *Fake = @fieldParentPtr("world", world);
    fake.print("x {x:0>8} {x:0>16} {x:0>16} {x:0>16};", .{ @as(u32, @bitCast(size)), @as(u64, @bitCast(x)), @as(u64, @bitCast(y)), @as(u64, @bitCast(z)) });
}

fn path(world: *World, _: *Entity, target: ?*Entity, x: i32, y: i32, z: i32, range: f32) ?*mc.PathEntity {
    const fake: *Fake = @fieldParentPtr("world", world);
    if (target != null) {
        fake.print("q {x:0>8};", .{@as(u32, @bitCast(range))});
    } else fake.print("w {d} {d} {d} {x:0>8};", .{ x, y, z, @as(u32, @bitCast(range)) });
    return null;
}

// The port passes a null sound name as an empty one.
fn playSound(p: *anyopaque, e: *Entity, name: []const u8, volume: f32, pitch: f32) void {
    Fake.playSoundAtEntity(p, e, if (name.len == 0) "null" else name, volume, pitch);
}

fn destroy(e: *Entity) void {
    switch (e.kind) {
        inline .creeper, .skeleton, .spider, .squid, .pig, .pig_zombie, .zombie, .arrow => |k| k.Type().destroy(oop.cast(k.Type(), e)),
        else => unreachable,
    }
}

fn create(kind: i32, world: *World) *Living {
    return switch (kind) {
        0 => oop.cast(Living, mc.EntityCreeper.init(world)),
        1 => oop.cast(Living, mc.EntitySkeleton.init(world)),
        2 => oop.cast(Living, mc.EntitySpider.init(world)),
        3 => oop.cast(Living, mc.EntitySquid.init(world)),
        4 => oop.cast(Living, mc.EntityPig.init(world)),
        5 => oop.cast(Living, mc.EntityPigZombie.init(world)),
        else => oop.cast(Living, mc.EntityZombie.init(world)),
    };
}

fn isMonster(kind: Entity.Kind) bool {
    return kind != .squid and kind != .pig;
}

fn setPosition(e: *Entity, x: f64, y: f64, z: f64) void {
    oop.virtual(Entity, "setPosition", e, .{ x, y, z });
}

fn nbt(e: *Entity, r: *const fixture.Record, i: usize) !void {
    const tag = try mc.NBTTagCompound.init(gpa);
    defer tag.destroy();
    oop.virtual(Entity, "writeEntityToNBT", e, .{tag});
    var bytes: std.Io.Writer.Allocating = .init(gpa);
    defer bytes.deinit();
    try mc.NBTBase.writeTag(&tag.base, &bytes.writer);
    try r.expectHashBytes(i, bytes.written());
}

fn extra(r: *const fixture.Record, e: *Entity, buddy: *mc.EntityPigZombie, player: *mc.EntityPlayer) !void {
    var floats: [14]f32 = undefined;
    var float_len: usize = 0;
    var ints: [5]i32 = undefined;
    var int_len: usize = 0;
    switch (e.kind) {
        .creeper => {
            const c = oop.cast(mc.EntityCreeper, e);
            floats[0] = c.setCreeperFlashTime(0.5);
            float_len = 1;
            ints[0..4].* = .{ e.data_watcher.getWatchableObjectByte(16), e.data_watcher.getWatchableObjectByte(17), c.time_since_ignited, c.last_active_time };
            int_len = 4;
        },
        .squid => {
            const s = oop.cast(mc.EntitySquid, e);
            floats = .{ s.field_21089_a, s.field_21088_b, s.field_21087_c, s.field_21086_f, s.field_21085_g, s.field_21084_h, s.field_21083_i, s.field_21082_j, s.random_motion_speed, s.field_21080_l, s.field_21079_m, s.random_motion_vec_x, s.random_motion_vec_y, s.random_motion_vec_z };
            float_len = 14;
        },
        .pig => {
            ints[0] = @intFromBool(oop.cast(mc.EntityPig, e).getSaddled());
            int_len = 1;
        },
        .pig_zombie => {
            const z = oop.cast(mc.EntityPigZombie, e);
            floats[0] = oop.cast(Living, e).move_speed;
            float_len = 1;
            const target = buddy.base.base.base.player_to_attack;
            ints = .{ z.anger_level, z.random_sound_delay, buddy.anger_level, buddy.random_sound_delay, @intFromBool(target == oop.cast(Entity, player)) };
            int_len = 5;
        },
        else => {},
    }
    try mob.expectFloats(r, 0, floats[0..float_len]);
    try mob.expectInts(r, 1, ints[0..int_len]);
}

test "the creeper, skeleton, spider, squid, pig and zombies behave as in b1.7.3" {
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
    const saved_unseeded = java.Random.unseeded_count.load(.monotonic);
    defer java.Random.unseeded_count.store(saved_unseeded, .monotonic);
    const saved_math = java.Math.random_source;
    defer java.Math.random_source = saved_math;

    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = Fake.getBlockId;
    vtable.getBlockMetadata = Fake.getBlockMetadata;
    vtable.checkChunksExist = Fake.checkChunksExist;
    vtable.canBlockBeRainedOn = Fake.canBlockBeRainedOn;
    vtable.canBlockSeeTheSky = canBlockSeeTheSky;
    vtable.getLightBrightness = Fake.getLightBrightness;
    vtable.getBlockLightValue = Fake.getBlockLightValue;
    vtable.getFullBlockLightValue = Fake.getFullBlockLightValue;
    vtable.getSavedLightValue = Fake.getSavedLightValue;
    vtable.rayTraceBlocks_do = Fake.rayTrace;
    vtable.spawnParticle = Fake.spawnParticle;
    vtable.playSoundAtEntity = playSound;
    vtable.entityJoinedWorld = joined;
    vtable.getEntitiesWithinAABBExcludingEntity = Fake.getEntities;
    var chunks: mc.IChunkProvider.VTable = undefined;
    chunks.chunkExists = Fake.chunkExists;

    var fake: Fake = .{ .world = .{ .rand = .init(0), .gpa = gpa } };
    const world = &fake.world;
    world.hooks = .{ .ptr = &fake, .vtable = &vtable };
    world.chunk_provider = .{ .ptr = &fake, .vtable = &chunks };
    world.explosion_hook = explode;
    world.path_hook = path;

    var player: mc.EntityPlayer = .{};
    const player_entity = oop.cast(Entity, &player);
    var current: ?*Living = null;
    var other: ?*mc.EntitySkeleton = null;
    var buddy: ?*mc.EntityPigZombie = null;
    const Scene = struct {
        fn end(c: ?*Living, o: ?*mc.EntitySkeleton, b: ?*mc.EntityPigZombie, f: *Fake) void {
            if (c) |v| destroy(&v.base);
            if (o) |v| v.destroy();
            if (b) |v| v.destroy();
            for (joined_others.items) |e| destroy(e);
            joined_others.clearRetainingCapacity();
            new_arrow = null;
            f.drop();
        }
    };
    defer {
        Scene.end(current, other, buddy, &fake);
        joined_others.deinit(gpa);
        joined_others = .empty;
        fake.items.deinit(gpa);
        fake.fireballs.deinit(gpa);
        fake.log.deinit(gpa);
        world.colliding_bounding_boxes.deinit(gpa);
        world.player_entities.deinit(gpa);
    }

    var it = fixture.iter(@embedFile("fixtures/EntityCreeper.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        mc.AxisAlignedBB.clearBoundingBoxPool();
        if (r.is("new")) {
            Scene.end(current, other, buddy, &fake);
            fake.log.clearRetainingCapacity();
            const kind = r.arg(i32, 0);
            fake.salt = r.arg(i32, 1);
            fake.density = r.arg(i32, 2);
            world.difficulty_setting = r.arg(i32, 3);
            world.multiplayer_world = r.arg(bool, 4);
            world.skylight_subtracted = 0;
            java.Math.random_source = .init(r.arg(i64, 6));
            arrow_seed = r.arg(i64, 17);
            mob.chooseUnseeded(r.arg(i64, 5));
            const e = create(kind, world);
            current = e;
            if (kind != 3) e.base.rand = .init(r.arg(i64, 5));
            e.base.setLocationAndAngles(r.arg(f64, 7), r.arg(f64, 8), r.arg(f64, 9), r.arg(f32, 10), 0.0);
            other = mc.EntitySkeleton.init(world);
            const o = oop.cast(Entity, other.?);
            o.rand = .init(r.arg(i64, 5) +% 1);
            o.setLocationAndAngles(r.arg(f64, 11), r.arg(f64, 8), r.arg(f64, 12), 0.0, 0.0);
            buddy = mc.EntityPigZombie.init(world);
            const b = oop.cast(Entity, buddy.?);
            b.rand = .init(r.arg(i64, 5) +% 2);
            b.setLocationAndAngles(r.arg(f64, 14), r.arg(f64, 8), r.arg(f64, 15), 0.0, 0.0);
            fake.near_len = 0;
            if (r.arg(bool, 13)) {
                fake.near[fake.near_len] = o;
                fake.near_len += 1;
            }
            if (r.arg(bool, 16)) {
                fake.near[fake.near_len] = b;
                fake.near_len += 1;
            }
            player = .{};
            // The fixture's player has no health, so a monster drops it on the next tick.
            player.base.health = 0;
            player.base.base.world_obj = world;
            player.base.base.width = 0.0;
            player.base.base.height = 1.8;
            world.player_entities.clearRetainingCapacity();
            try world.player_entities.append(gpa, &player);
            continue;
        }

        const living = current.?;
        const e = &living.base;
        const o = oop.cast(Entity, other.?);
        if (r.is("created") or r.is("lightning") or r.is("onDeath") or r.is("fall") or r.is("dropFewItems") or r.is("onLivingUpdate")) {
            if (r.is("lightning")) oop.virtual(Entity, "onStruckByLightning", e, .{null});
            if (r.is("onDeath")) oop.virtual(Living, "onDeath", living, .{if (r.arg(bool, 0)) o else null});
            if (r.is("fall")) {
                e.ridden_by_entity = if (r.arg(bool, 1)) o else null;
                living.health = 20;
                oop.virtual(Entity, "fall", e, .{r.arg(f32, 0)});
                e.ridden_by_entity = null;
            }
            if (r.is("dropFewItems")) oop.virtual(Living, "dropFewItems", living, .{});
            if (r.is("onLivingUpdate")) oop.virtual(Living, "onLivingUpdate", living, .{});
            try fake.state(r, 0, living);
        } else if (r.is("constants")) {
            try mob.expectFloats(r, 0, &.{ e.width, e.height, e.y_offset, living.move_speed, oop.virtual(Living, "getSoundVolume", living, .{}) });
            const strength: i32 = if (isMonster(e.kind)) oop.cast(mc.EntityMob, e).attack_strength else 0;
            try mob.expectInts(r, 1, &.{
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
        } else if (r.is("getHeldItem")) {
            const held = oop.virtual(Living, "getHeldItem", living, .{});
            try r.expect(i32, 0, if (held) |s| s.item_id else 0);
            try r.expect(i32, 1, if (held) |s| s.stack_size else 0);
            try r.expect(i32, 2, if (held) |s| s.getItemDamage() else 0);
        } else if (r.is("writeEntityToNBT")) {
            try nbt(e, r, 0);
        } else if (r.is("extra")) {
            try extra(r, e, buddy.?, &player);
        } else if (r.is("sky")) {
            world.skylight_subtracted = r.arg(i32, 0);
        } else if (r.is("revive")) {
            living.health = 20;
            e.is_dead = false;
            living.death_time = 0;
        } else if (r.is("onUpdate")) {
            setPosition(player_entity, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            player_entity.is_dead = r.arg(bool, 3);
            oop.virtual(Entity, "onUpdate", e, .{});
            try fake.state(r, 0, living);
        } else if (r.is("arrow")) {
            const a = oop.cast(Entity, new_arrow.?);
            new_arrow = null;
            try r.expectHashDoubles(0, &.{ a.pos_x, a.pos_y, a.pos_z, a.motion_x, a.motion_y, a.motion_z });
            try r.expect(f32, 1, a.rotation_yaw);
            try r.expect(f32, 2, a.rotation_pitch);
        } else if (r.is("shove")) {
            e.motion_x = r.arg(f64, 0);
            e.motion_y = r.arg(f64, 1);
            e.motion_z = r.arg(f64, 2);
            e.on_ground = r.arg(bool, 3);
            e.is_collided_horizontally = r.arg(bool, 4);
            try fake.state(r, 0, living);
        } else if (r.is("attackEntityFrom")) {
            const who = r.arg(i32, 0);
            living.health = 20;
            e.hearts_life = 0;
            setPosition(player_entity, r.arg(f64, 2), r.arg(f64, 3), r.arg(f64, 4));
            player_entity.is_dead = false;
            const by: ?*Entity = switch (who) {
                0 => null,
                1 => e,
                2 => o,
                else => player_entity,
            };
            try r.expect(bool, 0, oop.virtual(Entity, "attackEntityFrom", e, .{ by, r.arg(i32, 1) }));
            const target = oop.cast(Creature, e).player_to_attack;
            try r.expect(i32, 1, if (target == null) 0 else if (target == o) 2 else if (target == player_entity) 3 else 4);
            try fake.state(r, 2, living);
        } else if (r.is("attackEntity")) {
            const creature = oop.cast(Creature, e);
            setPosition(player_entity, r.arg(f64, 1), r.arg(f64, 2), r.arg(f64, 3));
            player_entity.is_dead = false;
            living.attack_time = r.arg(i32, 4);
            e.on_ground = r.arg(bool, 5);
            if (e.kind == .creeper) {
                oop.cast(mc.EntityCreeper, e).time_since_ignited = r.arg(i32, 6);
                try e.data_watcher.updateObject(e.gpa, 16, .{ .byte = @intCast(r.arg(i32, 7)) });
            }
            oop.virtual(Creature, "attackEntity", creature, .{ player_entity, r.arg(f32, 0) });
            try r.expect(bool, 0, creature.player_to_attack == null);
            try r.expect(bool, 1, creature.has_attacked);
            try fake.state(r, 2, living);
        } else if (r.is("findPlayerToAttack")) {
            setPosition(player_entity, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            player_entity.is_dead = false;
            const found = oop.virtual(Creature, "findPlayerToAttack", oop.cast(Creature, e), .{});
            try r.expect(bool, 0, found == player_entity);
            try fake.state(r, 1, living);
        } else if (r.is("getCanSpawnHere")) {
            setPosition(e, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            try r.expect(bool, 0, oop.virtual(Living, "getCanSpawnHere", living, .{}));
            try r.expect(i32, 1, e.rand.nextInt());
            try fake.state(r, 2, living);
        } else if (r.is("readEntityFromNBT")) {
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            oop.virtual(Entity, "writeEntityToNBT", e, .{tag});
            try tag.setBoolean("powered", r.arg(bool, 0));
            try tag.setBoolean("Saddle", r.arg(bool, 0));
            try tag.setShort("Anger", java.int.i2s(r.arg(i32, 1)));
            oop.virtual(Entity, "readEntityFromNBT", e, .{tag});
            try nbt(e, r, 0);
        } else if (r.is("attackBlockedEntity")) {
            oop.cast(mc.EntityCreeper, e).time_since_ignited = r.arg(i32, 0);
            oop.virtual(Creature, "attackBlockedEntity", oop.cast(Creature, e), .{ player_entity, 1.0 });
        } else if (r.is("interact")) {
            oop.cast(mc.EntityPig, e).setSaddled(r.arg(bool, 0));
            e.ridden_by_entity = switch (r.arg(i32, 1)) {
                0 => null,
                1 => player_entity,
                else => o,
            };
            try r.expect(bool, 0, oop.virtual(Entity, "interact", e, .{&player}));
            try r.expect(bool, 1, player_entity.riding_entity == e);
            try fake.state(r, 2, living);
            e.ridden_by_entity = null;
            player_entity.riding_entity = null;
        } else if (r.is("pigLightning")) {
            e.fire = r.arg(i32, 0);
            const drop = oop.virtual(Living, "getDropItemId", living, .{});
            oop.virtual(Entity, "onStruckByLightning", e, .{null});
            try r.expect(i32, 0, drop);
            try fake.state(r, 1, living);
            e.is_dead = false;
        } else if (r.is("squidChecks")) {
            try r.expect(bool, 0, oop.virtual(Entity, "interact", e, .{&player}));
            try r.expect(bool, 1, oop.virtual(Entity, "isInWater", e, .{}));
        } else if (r.is("spiderChecks")) {
            try r.expect(f64, 0, oop.virtual(Entity, "getMountedYOffset", e, .{}));
            try r.expect(bool, 1, oop.virtual(Living, "isOnLadder", living, .{}));
            try r.expect(bool, 2, oop.virtual(Entity, "canTriggerWalking", e, .{}));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
