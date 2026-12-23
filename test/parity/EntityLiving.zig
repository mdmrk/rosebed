const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Entity = mc.Entity;
const Living = mc.EntityLiving;
const World = mc.World;
const Block = mc.Block;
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
    return @bitCast(v);
}

fn bits32(v: f32) u32 {
    return @bitCast(v);
}

const Fake = struct {
    world: World,
    salt: i32 = 0,
    density: i32 = 0,
    liquid: i32 = 0,
    log: std.ArrayList(u8) = .empty,
    near: [2]*Entity = undefined,
    near_len: usize = 0,
    out: [2]*Entity = undefined,
    player: ?*Player = null,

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
    fn entityJoinedWorld(p: *anyopaque, e: *Entity) bool {
        const item = oop.cast(Item, e);
        from(p).print("j {d} {d} {d} {d} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>8} {x:0>8};", .{ item.item.item_id, item.item.stack_size, item.item.item_damage, item.delay_before_can_pickup, bits(e.pos_x), bits(e.pos_y), bits(e.pos_z), bits(e.motion_x), bits(e.motion_y), bits(e.motion_z), bits32(e.rotation_yaw), bits32(item.field_804_d) });
        item.destroy();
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
    fn getClosestPlayer(p: *anyopaque, x: f64, y: f64, z: f64, radius: f64) ?*Player {
        const player = from(p).player orelse return null;
        const e = oop.cast(Entity, player);
        const dx = e.pos_x - x;
        const dy = e.pos_y - y;
        const dz = e.pos_z - z;
        return if (radius < 0.0 or dx * dx + dy * dy + dz * dz < radius * radius) player else null;
    }
    fn chunkExists(_: *anyopaque, _: i32, _: i32) bool {
        return true;
    }
};

var fake: Fake = undefined;

const Scene = struct {
    mob: Living = .{},
    other: Living = .{},
    rider: Entity = .{},
    player: Player = .{},
    live: bool = false,

    fn clear(s: *Scene) void {
        if (s.live) {
            s.mob.base.deinit();
            s.other.base.deinit();
            s.rider.deinit();
        }
        s.live = false;
    }

    fn target(s: *Scene, who: i32) *Entity {
        return switch (who) {
            0 => &s.rider,
            1 => &s.other.base,
            else => oop.cast(Entity, &s.player),
        };
    }

    fn state(s: *Scene, r: *const fixture.Record, first: usize) !void {
        const m = &s.mob;
        const e = &m.base;
        const o = &s.other.base;
        const b = e.bounding_box;
        try r.expectHashDoubles(first, &.{ e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z, b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z, e.prev_pos_x, e.prev_pos_y, e.prev_pos_z, m.new_pos_x, m.new_pos_y, m.new_pos_z, m.new_rotation_yaw, m.new_rotation_pitch, s.rider.motion_x, s.rider.motion_y, s.rider.motion_z, o.pos_x, o.pos_z, o.motion_x, o.motion_y, o.motion_z });
        const floats = [_]f32{ e.rotation_yaw, e.rotation_pitch, e.prev_rotation_yaw, e.prev_rotation_pitch, e.y_size, e.y_offset, e.width, e.height, e.fall_distance, m.render_yaw_offset, m.prev_render_yaw_offset, m.field_9362_u, m.field_9361_v, m.field_9360_w, m.field_9359_x, m.field_704_r, m.field_705_q, m.field_703_s, m.attacked_at_yaw, m.swing_progress, m.prev_swing_progress, m.camera_pitch, m.random_yaw_velocity, m.move_strafing, m.move_forward, m.field_9363_r, m.field_9365_p, m.field_9325_u, e.step_height };
        var float_buf: [floats.len]f32 = undefined;
        for (floats, fixture.parseArray(f32, r.rets[first + 1], &float_buf), 0..) |actual, expected, i| {
            std.testing.expectEqual(bits32(expected), bits32(actual)) catch |err| {
                std.debug.print("float {d} of {d}\n", .{ i, floats.len });
                return err;
            };
        }
        const player = oop.cast(Entity, &s.player);
        const goal: i32 = if (m.current_target == null) -1 else if (m.current_target == player) 0 else 1;
        const ints = [_]i32{ m.health, m.prev_health, m.living_sound_time, m.hurt_time, m.max_hurt_time, m.death_time, m.attack_time, e.hearts_life, m.field_9346_af, m.entity_age, e.air, e.fire, @intFromBool(e.is_dead), @intFromBool(e.on_ground), @intFromBool(e.is_collided_horizontally), @intFromBool(m.is_jumping), m.new_pos_rotation_increments, m.num_ticks_to_chase_target, goal, @intFromBool(m.unused_flag), @intFromBool(e.been_attacked), @intFromBool(e.prevent_entity_spawning), @intFromBool(m.hasCurrentTarget()), @intFromBool(e.in_water) };
        var int_buf: [ints.len]i32 = undefined;
        try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[first + 2], &int_buf), &ints);
        try r.expectHashBytes(first + 3, fake.log.items);
        fake.log.clearRetainingCapacity();
    }
};

var scene: Scene = .{};

test "living entities behave as in b1.7.3" {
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
    vtable.entityJoinedWorld = Fake.entityJoinedWorld;
    vtable.getEntitiesWithinAABBExcludingEntity = Fake.getEntities;
    var chunks: mc.IChunkProvider.VTable = undefined;
    chunks.chunkExists = Fake.chunkExists;
    var spawn: World.SpawnHooks.VTable = undefined;
    spawn.getClosestPlayer = Fake.getClosestPlayer;

    fake = .{ .world = .{ .rand = .init(0), .gpa = gpa } };
    defer fake.log.deinit(gpa);
    defer fake.world.colliding_bounding_boxes.deinit(gpa);
    fake.world.hooks = .{ .ptr = &fake, .vtable = &vtable };
    fake.world.spawn_hooks = .{ .ptr = &fake, .vtable = &spawn };
    fake.world.chunk_provider = .{ .ptr = &fake, .vtable = &chunks };

    defer scene.clear();

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/EntityLiving.tsv"));
    var line: usize = 0;
    var scenes: usize = 0;
    errdefer std.debug.print("record {d}, scene {d}\n", .{ line, scenes });
    while (it.next()) |rec| {
        line += 1;
        try cov.handled(gpa, &rec);
        const r = &rec;
        mc.AxisAlignedBB.clearBoundingBoxPool();
        const m = &scene.mob;
        const e = &m.base;
        if (r.is("new")) {
            scenes += 1;
            scene.clear();
            scene = .{};
            fake.log.clearRetainingCapacity();
            fake.salt = r.arg(i32, 0);
            fake.density = r.arg(i32, 1);
            fake.liquid = r.arg(i32, 2);
            fake.world.multiplayer_world = r.arg(bool, 3);
            fake.world.singleplayer_world = r.arg(bool, 3);
            java.Math.random_source = .init(r.arg(i64, 4));
            const seed = r.arg(i64, 5);
            var at_buf: [9]f64 = undefined;
            const at = fixture.parseArray(f64, r.args[11], &at_buf);

            m.init(.living, &fake.world);
            e.rand = .init(seed);
            m.drop_item_id_hook = r.arg(i32, 12);
            e.setPosition(r.arg(f64, 6), r.arg(f64, 7), r.arg(f64, 8));
            scene.rider.init(.plain, &fake.world);
            scene.rider.setPosition(at[3], at[4], at[5]);
            scene.other.init(.living, &fake.world);
            scene.other.base.rand = .init(seed +% 1);
            scene.other.base.setPosition(at[6], at[7], at[8]);
            scene.live = true;
            fake.near_len = 0;
            if (r.arg(bool, 10)) {
                fake.near[0] = &scene.other.base;
                fake.near_len = 1;
            }
            fake.player = null;
            if (r.arg(bool, 9)) {
                const p = oop.cast(Entity, &scene.player);
                p.world_obj = &fake.world;
                p.pos_x = at[0];
                p.pos_y = at[1];
                p.pos_z = at[2];
                fake.player = &scene.player;
            }
            try scene.state(r, 0);
        } else if (r.is("onUpdate")) {
            oop.virtual(Entity, "onUpdate", e, .{});
            try scene.state(r, 0);
        } else if (r.is("attackEntityFrom")) {
            const who = r.arg(i32, 0);
            const by: ?*Entity = if (who == 0) null else scene.target(who - 1);
            try r.expect(bool, 0, oop.virtual(Entity, "attackEntityFrom", e, .{ by, r.arg(i32, 1) }));
            try scene.state(r, 1);
        } else if (r.is("heal")) {
            oop.virtual(Living, "heal", m, .{r.arg(i32, 0)});
            try scene.state(r, 0);
        } else if (r.is("setPositionAndRotation2")) {
            oop.virtual(Entity, "setPositionAndRotation2", e, .{ r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f32, 3), r.arg(f32, 4), r.arg(i32, 5) });
            try scene.state(r, 0);
        } else if (r.is("handleHealthUpdate")) {
            oop.virtual(Entity, "handleHealthUpdate", e, .{@as(i8, @intCast(r.arg(i32, 0)))});
            try scene.state(r, 0);
        } else if (r.is("faceEntity")) {
            m.faceEntity(scene.target(r.arg(i32, 0)), r.arg(f32, 1), r.arg(f32, 2));
            try scene.state(r, 0);
        } else if (r.is("knockBack")) {
            m.knockBack(&scene.rider, 1, r.arg(f64, 0), r.arg(f64, 1));
            try scene.state(r, 0);
        } else if (r.is("drive")) {
            e.setEntityFlag(1, r.arg(bool, 1));
            m.is_multiplayer_entity = r.arg(bool, 0);
            m.move_strafing = r.arg(f32, 2);
            m.move_forward = r.arg(f32, 3);
            m.is_jumping = r.arg(bool, 4);
            m.prev_swing_progress = m.swing_progress;
            m.swing_progress = r.arg(f32, 5);
            m.random_yaw_velocity = r.arg(f32, 6);
            try scene.state(r, 0);
        } else if (r.is("place")) {
            e.setPosition(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            e.motion_x = r.arg(f64, 3);
            e.motion_y = r.arg(f64, 4);
            e.motion_z = r.arg(f64, 5);
            try scene.state(r, 0);
        } else if (r.is("fall")) {
            oop.virtual(Entity, "fall", e, .{r.arg(f32, 0)});
            try scene.state(r, 0);
        } else if (r.is("kill")) {
            oop.virtual(Entity, "kill", e, .{});
            try scene.state(r, 0);
        } else if (r.is("setup")) {
            m.health = r.arg(i32, 0);
            m.death_time = r.arg(i32, 1);
            m.living_sound_time = r.arg(i32, 2);
            m.entity_age = r.arg(i32, 3);
            e.air = r.arg(i32, 4);
            e.fire = r.arg(i32, 5);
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
        } else if (r.is("readEntityFromNBT")) {
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            if (r.arg(bool, 0)) try tag.setShort("Health", @truncate(r.arg(i32, 1)));
            try tag.setShort("HurtTime", @truncate(r.arg(i32, 2)));
            try tag.setShort("DeathTime", @truncate(r.arg(i32, 3)));
            try tag.setShort("AttackTime", @truncate(r.arg(i32, 4)));
            oop.virtual(Entity, "readEntityFromNBT", e, .{tag});
            try scene.state(r, 0);
        } else if (r.is("spawnExplosionParticle")) {
            m.spawnExplosionParticle();
            try scene.state(r, 0);
        } else if (r.is("func_27021_X")) {
            m.despawnEntity();
            try scene.state(r, 0);
        } else if (r.is("updateRidden")) {
            e.riding_entity = &scene.rider;
            scene.rider.ridden_by_entity = e;
            oop.virtual(Entity, "updateRidden", e, .{});
            e.riding_entity = null;
            scene.rider.ridden_by_entity = null;
            try scene.state(r, 0);
        } else if (r.is("setSize")) {
            oop.virtual(Entity, "setSize", e, .{ r.arg(f32, 0), r.arg(f32, 1) });
            oop.virtual(Entity, "performHurtAnimation", e, .{});
            m.playLivingSound();
            try scene.state(r, 0);
        } else if (r.is("getLook")) {
            const partial = r.arg(f32, 0);
            const look = oop.virtual(Living, "getLook", m, .{partial});
            const at = m.getPosition(partial);
            const one = oop.virtual(Entity, "getLookVec", e, .{}).?;
            try r.expectHashDoubles(0, &.{ look.x_coord, look.y_coord, look.z_coord, at.x_coord, at.y_coord, at.z_coord, one.x_coord, one.y_coord, one.z_coord });
            try r.expect(f32, 1, m.getSwingProgress(partial));
        } else if (r.is("rayTrace")) {
            try r.expect(bool, 0, m.rayTrace(r.arg(f64, 0), r.arg(f32, 1)) != null);
            try scene.state(r, 1);
        } else if (r.is("canEntityBeSeen")) {
            try r.expect(bool, 0, m.canEntityBeSeen(scene.target(r.arg(i32, 0))));
            try scene.state(r, 1);
        } else if (r.is("queries")) {
            try r.expect(bool, 0, oop.virtual(Living, "getCanSpawnHere", m, .{}));
            try r.expect(bool, 1, oop.virtual(Living, "isOnLadder", m, .{}));
            try r.expect(bool, 2, oop.virtual(Entity, "isEntityAlive", e, .{}));
            try r.expect(bool, 3, oop.virtual(Entity, "canBeCollidedWith", e, .{}));
            try r.expect(bool, 4, oop.virtual(Entity, "canBePushed", e, .{}));
        } else if (r.is("getEyeHeight")) {
            try r.expect(f32, 0, oop.virtual(Entity, "getEyeHeight", e, .{}));
        } else if (r.is("getTalkInterval")) {
            try r.expect(i32, 0, oop.virtual(Living, "getTalkInterval", m, .{}));
        } else if (r.is("getSoundVolume")) {
            try r.expect(f32, 0, oop.virtual(Living, "getSoundVolume", m, .{}));
        } else if (r.is("getMaxSpawnedInChunk")) {
            try r.expect(i32, 0, oop.virtual(Living, "getMaxSpawnedInChunk", m, .{}));
        } else if (r.is("canBreatheUnderwater")) {
            try r.expect(bool, 0, oop.virtual(Living, "canBreatheUnderwater", m, .{}));
        } else if (r.is("canDespawn")) {
            try r.expect(bool, 0, oop.virtual(Living, "canDespawn", m, .{}));
        } else if (r.is("isPlayerSleeping")) {
            try r.expect(bool, 0, oop.virtual(Living, "isPlayerSleeping", m, .{}));
        } else if (r.is("getEntityTexture")) {
            try r.expect([]const u8, 0, oop.virtual(Entity, "getEntityTexture", e, .{}).?);
        } else if (r.is("func_25026_x")) {
            try r.expect(i32, 0, oop.virtual(Living, "getVerticalFaceSpeed", m, .{}));
        } else if (r.is("getHeldItem")) {
            try r.expect(bool, 0, oop.virtual(Living, "getHeldItem", m, .{}) == null);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
