const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const Entity = mc.Entity;
const World = mc.World;
const Block = mc.Block;

const gpa = std.testing.allocator;

const palette = [_]i32{ 1, 5, 12, 13, 8, 9, 10, 11, 51, 81, 30, 88, 78, 85, 44, 53, 20, 35, 18, 79, 80, 1, 9, 1 };

fn noise(x: i32, y: i32, z: i32, salt: i32) i32 {
    var h: i32 = (x *% 73428767) ^ (y *% 9122713) ^ (z *% 42317861) ^ (salt *% 1234577);
    h ^= java.int.iushr(h, 13);
    h *%= 0x5bd1e995;
    h ^= java.int.iushr(h, 15);
    return h;
}

const Fake = struct {
    world: World,
    salt: i32 = 0,
    density: i32 = 0,
    // A hit throws the probe off what it rides.
    thrown: bool = false,
    log: std.ArrayList(u8) = .empty,

    fn from(p: *anyopaque) *Fake {
        return @ptrCast(@alignCast(p));
    }

    fn print(self: *Fake, comptime format: []const u8, args: anytype) void {
        self.log.print(gpa, format, args) catch @panic("OOM");
    }

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const w = from(p);
        if (y < 0 or y >= 128) return 0;
        const h = noise(x, y, z, w.salt);
        const chance: i32 = if (y < 62) 9 else if (y < 64) w.density + 3 else w.density;
        return if (@mod(h, 10) < chance) palette[@intCast(@mod(h >> 8, @as(i32, palette.len)))] else 0;
    }
    fn getBlockMetadata(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return java.int.iushr(noise(x, y, z, from(p).salt), 4) & 7;
    }
    fn checkChunksExist(p: *anyopaque, x: i32, y: i32, z: i32, _: i32, _: i32, _: i32) bool {
        return @mod(noise(x, y, z, from(p).salt), 23) != 0;
    }
    fn canBlockBeRainedOn(p: *anyopaque, x: i32, y: i32, z: i32) bool {
        return @mod(noise(x, y, z, from(p).salt) >> 3, 9) == 0;
    }
    fn getLightBrightness(p: *anyopaque, x: i32, y: i32, z: i32) f32 {
        return @as(f32, @floatFromInt(java.int.iushr(noise(x, y, z, from(p).salt), 7) & 15)) / 15.0;
    }
    fn spawnParticle(p: *anyopaque, name: []const u8, x: f64, y: f64, z: f64, dx: f64, dy: f64, dz: f64) void {
        from(p).print("p {s} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ name, bits(x), bits(y), bits(z), bits(dx), bits(dy), bits(dz) });
    }
    fn playSoundAtEntity(p: *anyopaque, _: *Entity, name: []const u8, volume: f32, pitch: f32) void {
        from(p).print("a {s} {x:0>8} {x:0>8};", .{ name, @as(u32, @bitCast(volume)), @as(u32, @bitCast(pitch)) });
    }
    fn entityJoinedWorld(p: *anyopaque, e: *Entity) bool {
        const item = java.oop.cast(mc.EntityItem, e);
        from(p).print("j {d} {d} {d} {d} {x:0>16} {x:0>16} {x:0>16};", .{ item.item.item_id, item.item.stack_size, item.item.item_damage, item.delay_before_can_pickup, bits(e.pos_x), bits(e.pos_y), bits(e.pos_z) });
        item.destroy();
        return true;
    }
    fn getEntities(_: *anyopaque, _: ?*Entity, _: *mc.AxisAlignedBB) []const *Entity {
        return &.{};
    }
    fn chunkExists(_: *anyopaque, _: i32, _: i32) bool {
        return true;
    }
    fn attack(e: *Entity, _: ?*Entity, damage: i32) bool {
        const w: *Fake = @fieldParentPtr("world", e.world_obj.?);
        w.print("h {d};", .{damage});
        if (w.thrown) e.mountEntity(null);
        return true;
    }

    fn state(self: *Fake, r: *const fixture.Record, first: usize, e: *Entity) !void {
        const b = e.bounding_box;
        try expectDoubles(r, first, &.{ e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z, b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z, e.prev_pos_x, e.prev_pos_y, e.prev_pos_z, e.last_tick_pos_x, e.last_tick_pos_y, e.last_tick_pos_z });
        const floats = [_]f32{ e.rotation_yaw, e.rotation_pitch, e.prev_rotation_yaw, e.prev_rotation_pitch, e.y_size, e.fall_distance, e.distance_walked_modified, e.prev_distance_walked_modified };
        var float_buf: [8]f32 = undefined;
        for (floats, fixture.parseArray(f32, r.rets[first + 1], &float_buf)) |actual, expected| {
            try std.testing.expectEqual(@as(u32, @bitCast(expected)), @as(u32, @bitCast(actual)));
        }
        const ints = [_]i32{ @intFromBool(e.on_ground), @intFromBool(e.is_collided_horizontally), @intFromBool(e.is_collided_vertically), @intFromBool(e.is_collided), @intFromBool(e.is_in_web), e.fire, @intFromBool(e.isInWater()), @intFromBool(e.is_dead), e.data_watcher.getWatchableObjectByte(0), e.ticks_existed, @intFromBool(e.been_attacked), e.air, @intFromBool(e.riding_entity != null), @intFromBool(e.ridden_by_entity != null) };
        var int_buf: [14]i32 = undefined;
        try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[first + 2], &int_buf), &ints);
        try r.expect([]const u8, first + 3, self.log.items);
        self.log.clearRetainingCapacity();
    }
};

fn bits(v: f64) u64 {
    return @bitCast(v);
}

fn expectDoubles(r: *const fixture.Record, i: usize, actual: []const f64) !void {
    var buf: [18]f64 = undefined;
    const expected = fixture.parseArray(f64, r.rets[i], &buf);
    try std.testing.expectEqual(expected.len, actual.len);
    for (expected, actual) |e, a| try std.testing.expectEqual(bits(e), bits(a));
}

test "entities move, burn, ride and save as in b1.7.3" {
    try check(@embedFile("fixtures/EntityBase.tsv"), .client);
}

pub fn check(text: []const u8, recorded: @TypeOf(mc.side)) !void {
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();

    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = Fake.getBlockId;
    vtable.getBlockMetadata = Fake.getBlockMetadata;
    vtable.checkChunksExist = Fake.checkChunksExist;
    vtable.canBlockBeRainedOn = Fake.canBlockBeRainedOn;
    vtable.getLightBrightness = Fake.getLightBrightness;
    vtable.spawnParticle = Fake.spawnParticle;
    vtable.playSoundAtEntity = Fake.playSoundAtEntity;
    vtable.entityJoinedWorld = Fake.entityJoinedWorld;
    vtable.getEntitiesWithinAABBExcludingEntity = Fake.getEntities;
    var chunks: mc.IChunkProvider.VTable = undefined;
    chunks.chunkExists = Fake.chunkExists;

    var fake: Fake = .{ .world = .{ .rand = .init(0), .gpa = gpa } };
    defer fake.log.deinit(gpa);
    defer fake.world.colliding_bounding_boxes.deinit(gpa);
    fake.world.hooks = .{ .ptr = &fake, .vtable = &vtable };
    fake.world.chunk_provider = .{ .ptr = &fake, .vtable = &chunks };

    var e: Entity = .{};
    var o: Entity = .{};
    defer e.deinit();
    defer o.deinit();

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(text);
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        mc.AxisAlignedBB.clearBoundingBoxPool();
        if (r.is("new")) {
            fake.salt = r.arg(i32, 0);
            fake.density = r.arg(i32, 1);
            fake.world.multiplayer_world = r.arg(bool, 7);
            fake.world.singleplayer_world = r.arg(bool, 7);
            e.deinit();
            o.deinit();
            e.init(.plain, &fake.world);
            o.init(.plain, &fake.world);
            e.setSize(r.arg(f32, 2), r.arg(f32, 3));
            e.y_offset = r.arg(f32, 4);
            e.step_height = r.arg(f32, 5);
            e.is_immune_to_fire = r.arg(bool, 6);
            e.no_clip = r.arg(bool, 8);
            e.field_9293_a_m = !r.arg(bool, 9);
            if (r.arg(bool, 10)) e.attack_hook = Fake.attack;
            const seed = r.arg(i64, 11);
            e.rand = .init(seed);
            o.rand = .init(seed +% 1);
            e.setPosition(r.arg(f64, 12), r.arg(f64, 13), r.arg(f64, 14));
            try r.expect(bool, 0, e.equals(&o));
            try r.expect(bool, 1, e.equals(&e));
            try r.expect(bool, 2, e.equals(null));
            try r.expect(bool, 3, e.hashCode() == e.entity_id);
            try r.expect(i32, 4, o.entity_id - e.entity_id);
        } else if (r.is("moveEntity")) {
            const dx = r.arg(f64, 0);
            const dy = r.arg(f64, 1);
            const dz = r.arg(f64, 2);
            const ground = r.arg(i32, 4);
            if (ground < 2) e.on_ground = ground == 0;
            e.setEntityFlag(1, r.arg(bool, 3));
            e.setVelocity(dx, dy, dz);
            e.moveEntity(dx, dy, dz);
            try fake.state(r, 0, &e);
        } else if (r.is("onUpdate")) {
            e.onUpdate();
            try fake.state(r, 0, &e);
        } else if (r.is("place")) {
            const how = r.arg(i32, 0);
            const x = r.arg(f64, 1);
            const y = r.arg(f64, 2);
            const z = r.arg(f64, 3);
            const yaw = r.arg(f32, 4);
            const pitch = r.arg(f32, 5);
            if (how == 0) {
                e.setPositionAndRotation(x, y, z, yaw, pitch);
            } else if (how == 1) {
                e.setLocationAndAngles(x, y, z, yaw, pitch);
            } else e.setPositionAndRotation2(x, y, z, yaw, pitch, 3);
            try fake.state(r, 0, &e);
        } else if (r.is("fly")) {
            e.moveFlying(r.arg(f32, 0), r.arg(f32, 1), r.arg(f32, 2));
            e.func_346_d(r.arg(f32, 3), r.arg(f32, 4));
            try fake.state(r, 0, &e);
        } else if (r.is("pushOutOfBlocks")) {
            try r.expect(bool, 0, e.pushOutOfBlocks(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2)));
            try fake.state(r, 1, &e);
        } else if (r.is("query")) {
            const dx = r.arg(f64, 0);
            const dy = r.arg(f64, 1);
            const dz = r.arg(f64, 2);
            e.entity_brightness = r.arg(f32, 3);
            e.render_distance_weight = r.arg(f64, 4);
            const from: mc.Vec3D = .createVector(e.pos_x + dx * 30.0, e.pos_y + dy, e.pos_z + dz * 30.0);
            const answers = [_]bool{
                e.isOffsetPositionInLiquid(dx * 0.3, dy, dz * 0.3),
                e.isInsideOfMaterial(mc.Material.water),
                e.isInsideOfMaterial(mc.Material.rock),
                e.isEntityInsideOpaqueBlock(),
                e.handleLavaMovement(),
                e.isWet(),
                e.isBurning(),
                e.isRiding(),
                e.isSneaking(),
                e.isEntityAlive(),
                e.isInRangeToRenderDist(r.arg(f64, 5)),
                e.isInRangeToRenderVec3D(from),
            };
            var mask: i32 = 0;
            for (answers, 0..) |yes, i| {
                if (yes) mask |= java.int.ishl(1, @intCast(i));
            }
            // The server's entities have no isBurning, isRiding nor distance to be drawn.
            if (recorded == .server) mask &= ~@as(i32, 64 | 128 | 1024 | 2048);
            try r.expect(i32, 0, mask);
            try r.expect(f32, 1, e.getEntityBrightness(1.0));
            try r.expect(f32, 2, e.getDistanceToEntity(&o));
            try r.expect(f64, 3, e.getDistanceSq(dx, dy, dz));
            try r.expect(f64, 4, e.getDistance(dx, dy, dz));
            try r.expect(f64, 5, e.getDistanceSqToEntity(&o));
            try r.expect(f64, 6, e.getMountedYOffset());
            try r.expect(f64, 7, e.getYOffset());
            if (recorded == .client) try r.expect(f32, 8, e.getShadowSize());
            try r.expect([]const u8, 9, fake.log.items);
            fake.log.clearRetainingCapacity();
        } else if (r.is("applyEntityCollision")) {
            o.setPosition(r.arg(f64, 0), e.pos_y, r.arg(f64, 1));
            o.motion_x = 0.0;
            o.motion_z = 0.0;
            e.entity_collision_reduction = r.arg(f32, 2);
            e.applyEntityCollision(&o);
            try r.expect(f64, 0, o.motion_x);
            try r.expect(f64, 1, o.motion_z);
            try fake.state(r, 2, &e);
        } else if (r.is("ride")) {
            const how = r.arg(i32, 5);
            o.setPosition(r.arg(f64, 0), 70.0, r.arg(f64, 1));
            e.mountEntity(&o);
            o.rotation_yaw = r.arg(f32, 2);
            o.prev_rotation_yaw = r.arg(f32, 3);
            o.rotation_pitch = r.arg(f32, 4);
            o.is_dead = how == 0;
            e.updateRidden();
            try fake.state(r, 0, &e);
            // The `dismount` record that follows.
            o.is_dead = false;
            if (e.riding_entity != null) e.mountEntity(if (how == 1) &o else null);
            o.ridden_by_entity = null;
        } else if (r.is("dismount")) {
            try fake.state(r, 0, &e);
        } else if (r.is("dropAndStrike")) {
            _ = e.dropItemWithOffset(r.arg(i32, 0), r.arg(i32, 1), r.arg(f32, 2));
            e.onStruckByLightning(null);
            try fake.state(r, 0, &e);
        } else if (r.is("writeToNBT")) {
            e.fire = r.arg(i32, 0);
            e.air = r.arg(i32, 1);
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            e.writeToNBT(tag);
            var bytes: std.Io.Writer.Allocating = .init(gpa);
            defer bytes.deinit();
            try mc.NBTBase.writeTag(&tag.base, &bytes.writer);
            try r.expectHashBytes(0, bytes.written());
        } else if (r.is("readFromNBT")) {
            var buf: [6]f64 = undefined;
            const v = fixture.parseArray(f64, r.args[0], &buf);
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            try tag.setTag("Pos", &Entity.newDoubleNBTList(gpa, v[0..3]).base);
            try tag.setTag("Motion", &Entity.newDoubleNBTList(gpa, v[3..6]).base);
            try tag.setTag("Rotation", &Entity.newFloatNBTList(gpa, &.{ r.arg(f32, 1), r.arg(f32, 2) }).base);
            try tag.setFloat("FallDistance", r.arg(f32, 3));
            try tag.setShort("Fire", @intCast(r.arg(i32, 4)));
            try tag.setShort("Air", @intCast(r.arg(i32, 5)));
            try tag.setBoolean("OnGround", r.arg(bool, 6));
            e.readFromNBT(tag);
            try fake.state(r, 0, &e);
        } else if (r.is("preparePlayerToSpawn")) {
            e.setPosition(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            e.preparePlayerToSpawn();
            try fake.state(r, 0, &e);
        } else if (r.is("thrown")) {
            e.setPositionAndRotation(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), 10.0, 20.0);
            e.fire = r.arg(i32, 3);
            o.setPosition(r.arg(f64, 2), 70.0, r.arg(f64, 0));
            o.rotation_yaw = 50.0;
            e.mountEntity(&o);
            o.is_dead = r.arg(bool, 4);
            fake.thrown = true;
            if (r.arg(bool, 5)) e.onUpdate() else e.updateRidden();
            fake.thrown = false;
            try r.expect(bool, 0, o.ridden_by_entity == null);
            try fake.state(r, 1, &e);
            o.is_dead = false;
            e.riding_entity = null;
            o.ridden_by_entity = null;
        } else if (r.is("noWorld")) {
            e.setPositionAndRotation(0.5, 60.0, 0.5, 10.0, 20.0);
            e.setVelocity(0.1, 0.2, 0.3);
            e.world_obj = null;
            e.preparePlayerToSpawn();
            e.world_obj = &fake.world;
            try fake.state(r, 0, &e);
        } else if (r.is("nothing")) {
            const texture = e.getEntityTexture();
            e.performHurtAnimation();
            e.outfitWithItem(1, 2, 3);
            try r.expect(bool, 0, texture == null);
            try fake.state(r, 1, &e);
        } else if (r.is("moveFlying")) {
            // The server turns nobody with a mouse, so its `fly` is only this.
            e.moveFlying(r.arg(f32, 0), r.arg(f32, 1), r.arg(f32, 2));
            try fake.state(r, 0, &e);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
