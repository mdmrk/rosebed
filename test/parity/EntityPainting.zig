const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Entity = mc.Entity;
const World = mc.World;
const Block = mc.Block;
const Painting = mc.EntityPainting;
const Item = mc.EntityItem;
const Sand = mc.EntityFallingSand;
const Boat = mc.EntityBoat;

const gpa = std.testing.allocator;

const solid = [_]i32{ 1, 5, 12, 17, 20, 35, 4, 45 };
const other_ids = [_]i32{ 0, 0, 9, 50, 30, 85, 53, 44, 18, 78, 81, 37 };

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
    holes: i32 = 0,
    clutter: i32 = 0,
    along_z: bool = false,
    plane: i32 = 0,
    log: std.ArrayList(u8) = .empty,
    near: [1]*Entity = undefined,
    near_len: usize = 0,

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
        const pick: usize = @intCast(java.int.iushr(h, 8) & 1023);
        if ((if (w.along_z) z else x) == w.plane) return if (@mod(h, 100) < w.holes) other_ids[pick % other_ids.len] else solid[pick % solid.len];
        if (@mod(h, 100) >= w.clutter) return 0;
        return if (pick % 2 == 0) solid[(pick >> 1) % solid.len] else other_ids[(pick >> 1) % other_ids.len];
    }
    fn getBlockMetadata(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return java.int.iushr(noise(x, y, z, from(p).salt), 4) & 7;
    }
    fn entityJoinedWorld(p: *anyopaque, e: *Entity) bool {
        const item = oop.cast(Item, e);
        from(p).print("j {d} {d} {d} {d} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>8};", .{ item.item.item_id, item.item.stack_size, item.item.item_damage, item.delay_before_can_pickup, bits(e.pos_x), bits(e.pos_y), bits(e.pos_z), bits(e.motion_x), bits(e.motion_y), bits(e.motion_z), bits32(e.rotation_yaw) });
        item.destroy();
        return true;
    }
    fn getEntities(p: *anyopaque, _: ?*Entity, b: *mc.AxisAlignedBB) []const *Entity {
        const w = from(p);
        w.print("q {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ bits(b.min_x), bits(b.min_y), bits(b.min_z), bits(b.max_x), bits(b.max_y), bits(b.max_z) });
        return w.near[0..w.near_len];
    }
    fn chunkExists(_: *anyopaque, _: i32, _: i32) bool {
        return true;
    }
};

var fake: Fake = undefined;

const Scene = struct {
    painting: ?*Painting = null,
    other_painting: ?*Painting = null,
    sand: ?*Sand = null,
    boat: ?*Boat = null,

    fn clear(s: *Scene) void {
        if (s.painting) |p| p.destroy();
        if (s.other_painting) |p| p.destroy();
        if (s.sand) |e| e.destroy();
        if (s.boat) |e| e.destroy();
        s.* = .{};
    }

    fn state(s: *Scene, r: *const fixture.Record, first: usize) !void {
        const p = s.painting.?;
        const e = &p.base;
        const b = e.bounding_box;
        try r.expectHashDoubles(first, &.{ e.pos_x, e.pos_y, e.pos_z, b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z });
        const floats = [_]f32{ e.rotation_yaw, e.rotation_pitch, e.prev_rotation_yaw, e.width, e.height, e.y_offset };
        var float_buf: [6]f32 = undefined;
        for (floats, fixture.parseArray(f32, r.rets[first + 1], &float_buf)) |actual, expected| {
            try std.testing.expectEqual(bits32(expected), bits32(actual));
        }
        const art: i32 = if (p.art) |a| @backingInt(a) else -1;
        const ints = [_]i32{ p.direction, p.x_position, p.y_position, p.z_position, art, p.field_695_c, @intFromBool(e.is_dead), @intFromBool(e.been_attacked) };
        var int_buf: [8]i32 = undefined;
        try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[first + 2], &int_buf), &ints);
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

test "paintings behave as in b1.7.3" {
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
    vtable.entityJoinedWorld = Fake.entityJoinedWorld;
    vtable.getEntitiesWithinAABBExcludingEntity = Fake.getEntities;
    var chunks: mc.IChunkProvider.VTable = undefined;
    chunks.chunkExists = Fake.chunkExists;

    fake = .{ .world = .{ .rand = .init(0), .gpa = gpa } };
    defer fake.log.deinit(gpa);
    defer fake.world.colliding_bounding_boxes.deinit(gpa);
    fake.world.hooks = .{ .ptr = &fake, .vtable = &vtable };
    fake.world.chunk_provider = .{ .ptr = &fake, .vtable = &chunks };

    var scene: Scene = .{};
    defer scene.clear();

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/EntityPainting.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        mc.AxisAlignedBB.clearBoundingBoxPool();
        if (r.is("new")) {
            scene.clear();
            fake.log.clearRetainingCapacity();
            const kind = r.arg(i32, 0);
            fake.salt = r.arg(i32, 1);
            fake.holes = r.arg(i32, 2);
            fake.clutter = r.arg(i32, 3);
            const x = r.arg(i32, 4);
            const y = r.arg(i32, 5);
            const z = r.arg(i32, 6);
            const dir = r.arg(i32, 7);
            fake.along_z = dir == 0 or dir == 2;
            fake.plane = if (fake.along_z) z else x;
            fake.world.multiplayer_world = r.arg(bool, 8);
            fake.world.singleplayer_world = r.arg(bool, 8);

            const other = r.arg(i32, 12);
            const ox = r.arg(f64, 13);
            const oy = r.arg(f64, 14);
            const oz = r.arg(f64, 15);
            fake.near_len = 0;
            if (other == 1) {
                scene.other_painting = Painting.initWorld(&fake.world);
                fake.near[0] = &scene.other_painting.?.base;
            } else if (other == 2) {
                scene.sand = Sand.create(&fake.world, ox, oy, oz, 12);
                fake.near[0] = &scene.sand.?.base;
            } else if (other == 3) {
                scene.boat = Boat.init(&fake.world, ox, oy, oz);
                fake.near[0] = &scene.boat.?.base;
            }
            if (other != 0) fake.near_len = 1;

            java.Math.random_source = .init(r.arg(i64, 9));
            chooseUnseeded(r.arg(i64, 10));
            scene.painting = switch (kind) {
                0 => Painting.initWorld(&fake.world),
                1 => Painting.init(&fake.world, x, y, z, dir),
                else => Painting.initMotive(&fake.world, x, y, z, dir, r.arg([]const u8, 11)),
            };
            try scene.state(r, 0);
            continue;
        }

        const p = scene.painting.?;
        const e = &p.base;
        if (r.is("func_410_i")) {
            try r.expect(bool, 0, p.func_410_i());
            try scene.state(r, 1);
        } else if (r.is("onUpdate")) {
            p.field_695_c = r.arg(i32, 0);
            oop.virtual(Entity, "onUpdate", e, .{});
            oop.virtual(Entity, "onUpdate", e, .{});
            try scene.state(r, 0);
        } else if (r.is("attackEntityFrom")) {
            try r.expect(bool, 0, oop.virtual(Entity, "attackEntityFrom", e, .{ null, 1 }));
            try scene.state(r, 1);
        } else if (r.is("moveEntity")) {
            oop.virtual(Entity, "moveEntity", e, .{ r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2) });
            try scene.state(r, 0);
        } else if (r.is("addVelocity")) {
            oop.virtual(Entity, "addVelocity", e, .{ r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2) });
            try scene.state(r, 0);
        } else if (r.is("readEntityFromNBT")) {
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            try tag.setByte("Dir", @truncate(r.arg(i32, 0)));
            try tag.setString("Motive", r.arg([]const u8, 1)[1..]);
            try tag.setInteger("TileX", r.arg(i32, 2));
            try tag.setInteger("TileY", r.arg(i32, 3));
            try tag.setInteger("TileZ", r.arg(i32, 4));
            oop.virtual(Entity, "readEntityFromNBT", e, .{tag});
            try scene.state(r, 0);
        } else if (r.is("writeEntityToNBT")) {
            const tag = try mc.NBTTagCompound.init(gpa);
            defer tag.destroy();
            oop.virtual(Entity, "writeEntityToNBT", e, .{tag});
            var bytes: std.Io.Writer.Allocating = .init(gpa);
            defer bytes.deinit();
            try mc.NBTBase.writeTag(&tag.base, &bytes.writer);
            try r.expectHashBytes(0, bytes.written());
        } else if (r.is("func_412_b")) {
            p.func_412_b(r.arg(i32, 0));
            try scene.state(r, 0);
        } else if (r.is("canBeCollidedWith")) {
            try r.expect(bool, 0, oop.virtual(Entity, "canBeCollidedWith", e, .{}));
        } else if (r.is("flags")) {
            e.is_dead = r.arg(bool, 0);
            fake.world.multiplayer_world = r.arg(bool, 1);
            fake.world.singleplayer_world = r.arg(bool, 1);
            try scene.state(r, 0);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
