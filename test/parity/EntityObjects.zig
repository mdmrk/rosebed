const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Entity = mc.Entity;
const World = mc.World;
const Block = mc.Block;
const Item = mc.EntityItem;
const Sand = mc.EntityFallingSand;
const Boat = mc.EntityBoat;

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
    return @bitCast(v);
}

fn bits32(v: f32) u32 {
    return @bitCast(v);
}

const Fake = struct {
    world: World,
    salt: i32 = 0,
    density: i32 = 0,
    sea: bool = false,
    log: std.ArrayList(u8) = .empty,
    near: [1]*Entity = undefined,
    near_len: usize = 0,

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
    fn setBlockWithNotify(p: *anyopaque, x: i32, y: i32, z: i32, id: i32) bool {
        from(p).print("s {d} {d} {d} {d};", .{ x, y, z, id });
        return @mod(hash(p, x, y, z) >> 5, 4) != 0;
    }
    fn canBlockBePlacedAt(p: *anyopaque, id: i32, x: i32, y: i32, z: i32, ignore: bool, face: i32) bool {
        from(p).print("c {d} {d} {d} {d} {} {d};", .{ id, x, y, z, ignore, face });
        return @mod(hash(p, x, y, z) >> 9, 4) != 0;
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
        return if (w.near_len == 1 and w.near[0] != skip) w.near[0..1] else &.{};
    }
    fn chunkExists(_: *anyopaque, _: i32, _: i32) bool {
        return true;
    }

    fn state(self: *Fake, r: *const fixture.Record, first: usize, e: *Entity) !void {
        const b = e.bounding_box;
        try r.expectHashDoubles(first, &.{ e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z, b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z, e.prev_pos_x, e.prev_pos_y, e.prev_pos_z });
        const floats = [_]f32{ e.rotation_yaw, e.rotation_pitch, e.prev_rotation_yaw, e.prev_rotation_pitch, e.y_size, e.fall_distance };
        var float_buf: [6]f32 = undefined;
        for (floats, fixture.parseArray(f32, r.rets[first + 1], &float_buf)) |actual, expected| {
            try std.testing.expectEqual(bits32(expected), bits32(actual));
        }
        const own: [4]i32 = switch (e.kind) {
            .item => blk: {
                const s = oop.cast(Item, e);
                break :blk .{ s.age, s.health, s.delay_before_can_pickup, s.field_803_e };
            },
            .falling_sand => blk: {
                const s = oop.cast(Sand, e);
                break :blk .{ s.block_id, s.fall_time, 0, 0 };
            },
            else => blk: {
                const s = oop.cast(Boat, e);
                break :blk .{ s.boat_current_damage, s.boat_time_since_hit, s.boat_rock_direction, s.field_9394_d };
            },
        };
        const ints = [_]i32{ @intFromBool(e.on_ground), @intFromBool(e.is_collided_horizontally), @intFromBool(e.is_collided_vertically), @intFromBool(e.isInWater()), @intFromBool(e.is_dead), e.fire, @intFromBool(e.been_attacked), @intFromBool(e.ridden_by_entity != null), own[0], own[1], own[2], own[3] };
        var int_buf: [12]i32 = undefined;
        try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[first + 2], &int_buf), &ints);
        try r.expectHashBytes(first + 3, self.log.items);
        self.log.clearRetainingCapacity();
    }
};

const Scene = struct {
    e: ?*Entity = null,
    other: ?*Boat = null,
    rider: Entity = .{},

    fn clear(s: *Scene) void {
        if (s.e) |e| switch (e.kind) {
            .item => oop.cast(Item, e).destroy(),
            .falling_sand => oop.cast(Sand, e).destroy(),
            else => oop.cast(Boat, e).destroy(),
        };
        if (s.other) |o| o.destroy();
        s.rider.deinit();
        s.* = .{};
    }
};

test "items, falling sand and boats behave as in b1.7.3" {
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
    vtable.canBlockBePlacedAt = Fake.canBlockBePlacedAt;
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

    var scene: Scene = .{};
    defer scene.clear();

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/EntityObjects.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        mc.AxisAlignedBB.clearBoundingBoxPool();
        if (r.is("new")) {
            scene.clear();
            fake.log.clearRetainingCapacity();
            fake.near_len = 0;
            const kind = r.arg(i32, 0);
            fake.salt = r.arg(i32, 1);
            fake.density = r.arg(i32, 2);
            fake.sea = r.arg(bool, 3);
            fake.world.multiplayer_world = r.arg(bool, 4);
            fake.world.singleplayer_world = r.arg(bool, 4);
            java.Math.random_source = .init(r.arg(i64, 5));
            const x = r.arg(f64, 7);
            const y = r.arg(f64, 8);
            const z = r.arg(f64, 9);
            const id = r.arg(i32, 10);
            scene.e = switch (kind) {
                0 => &Item.create(&fake.world, x, y, z, .init(id, r.arg(i32, 11), r.arg(i32, 12))).base,
                1 => &Sand.create(&fake.world, x, y, z, id).base,
                else => &Boat.init(&fake.world, x, y, z).base,
            };
            const e = scene.e.?;
            e.rand = .init(r.arg(i64, 6));
            scene.rider.init(.plain, &fake.world);
            if (kind == 2) {
                scene.other = Boat.init(&fake.world, r.arg(f64, 14), y, r.arg(f64, 15));
                if (r.arg(bool, 13)) {
                    fake.near[0] = &scene.other.?.base;
                    fake.near_len = 1;
                }
            }
            try fake.state(r, 0, e);
            continue;
        }

        const e = scene.e.?;
        if (r.is("onUpdate")) {
            oop.virtual(Entity, "onUpdate", e, .{});
            try fake.state(r, 0, e);
        } else if (r.is("setVelocity")) {
            oop.virtual(Entity, "setVelocity", e, .{ r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2) });
            try fake.state(r, 0, e);
        } else if (r.is("attackEntityFrom")) {
            try r.expect(bool, 0, oop.virtual(Entity, "attackEntityFrom", e, .{ null, r.arg(i32, 0) }));
            try fake.state(r, 1, e);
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
            const item = try mc.NBTTagCompound.init(gpa);
            const age: i16 = @intCast(r.arg(i32, 1));
            try item.setShort("id", @intCast(r.arg(i32, 2)));
            try item.setByte("Count", @intCast(r.arg(i32, 3)));
            try item.setShort("Damage", age);
            try tag.setShort("Health", @intCast(r.arg(i32, 0)));
            try tag.setShort("Age", age);
            try tag.setCompoundTag("Item", item);
            try tag.setByte("Tile", @intCast(r.arg(i32, 4)));
            oop.virtual(Entity, "readEntityFromNBT", e, .{tag});
            if (e.kind == .item) {
                const stack = oop.cast(Item, e).item;
                try r.expect(i32, 0, stack.item_id);
                try r.expect(i32, 1, stack.stack_size);
                try r.expect(i32, 2, stack.item_damage);
            }
            try fake.state(r, 3, e);
        } else if (r.is("dealFireDamage")) {
            oop.virtual(Entity, "dealFireDamage", e, .{r.arg(i32, 0)});
            try fake.state(r, 0, e);
        } else if (r.is("longFall")) {
            // The generator records the fall time after the update.
            const sand = oop.cast(Sand, e);
            sand.fall_time = if (sand.block_id == 0) r.arg(i32, 0) else r.arg(i32, 0) - 1;
            sand.onUpdate();
            try fake.state(r, 0, e);
        } else if (r.is("setPositionAndRotation2")) {
            oop.virtual(Entity, "setPositionAndRotation2", e, .{ r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f32, 3), r.arg(f32, 4), r.arg(i32, 5) });
            try fake.state(r, 0, e);
        } else if (r.is("boat")) {
            const how = r.arg(i32, 0);
            const rider = &scene.rider;
            if (how == 0) {
                oop.virtual(Entity, "performHurtAnimation", e, .{});
            } else if (how == 1) {
                rider.is_dead = false;
                rider.motion_x = r.arg(f64, 1);
                rider.motion_z = r.arg(f64, 2);
                if (rider.riding_entity != e) rider.mountEntity(e);
            } else rider.is_dead = true;
            try fake.state(r, 0, e);
        } else if (r.is("updateRiderPosition")) {
            oop.virtual(Entity, "updateRiderPosition", e, .{});
            try r.expect(f64, 0, scene.rider.pos_x);
            try r.expect(f64, 1, scene.rider.pos_y);
            try r.expect(f64, 2, scene.rider.pos_z);
            try fake.state(r, 3, e);
        } else if (r.is("query")) {
            const rider = &scene.rider;
            try r.expect(bool, 0, oop.virtual(Entity, "canBeCollidedWith", e, .{}));
            try r.expect(bool, 1, oop.virtual(Entity, "canBePushed", e, .{}));
            try r.expect(bool, 2, oop.virtual(Entity, "canTriggerWalking", e, .{}));
            try r.expect(f32, 3, oop.virtual(Entity, "getShadowSize", e, .{}));
            try r.expect(f64, 4, oop.virtual(Entity, "getMountedYOffset", e, .{}));
            const own = oop.virtual(Entity, "getBoundingBox", e, .{});
            try r.expect(bool, 5, own != null and own.? == &e.bounding_box);
            const with = oop.virtual(Entity, "getCollisionBox", e, .{rider});
            try r.expect(bool, 6, with != null and with.? == &rider.bounding_box);
            try fake.state(r, 7, e);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
