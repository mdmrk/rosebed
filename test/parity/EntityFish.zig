const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Entity = mc.Entity;
const World = mc.World;
const Block = mc.Block;
const Fish = mc.EntityFish;
const Player = mc.EntityPlayer;
const Item = mc.EntityItem;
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
    near: [2]*Entity = undefined,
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
        return @mod(hash(p, x, y, z) >> 3, 3) == 0;
    }
    fn getLightBrightness(p: *anyopaque, x: i32, y: i32, z: i32) f32 {
        return @as(f32, @floatFromInt(java.int.iushr(hash(p, x, y, z), 7) & 15)) / 15.0;
    }
    fn setBlockWithNotify(p: *anyopaque, x: i32, y: i32, z: i32, id: i32) bool {
        from(p).print("s {d} {d} {d} {d};", .{ x, y, z, id });
        return @mod(hash(p, x, y, z) >> 5, 4) != 0;
    }
    fn rayTrace(p: *anyopaque, a: Vec3D, b: Vec3D, liquids: bool) ?mc.MovingObjectPosition {
        from(p).print("t {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {};", .{ bits(a.x_coord), bits(a.y_coord), bits(a.z_coord), bits(b.x_coord), bits(b.y_coord), bits(b.z_coord), liquids });
        const x = java.int.d2i(@floor(a.x_coord * 4));
        const y = java.int.d2i(@floor(a.y_coord * 4));
        const z = java.int.d2i(@floor(a.z_coord * 4));
        if (@mod(hash(p, x, y, z) >> 11, 12) != 0) return null;
        return .initTile(x, y, z, 1, .createVector((a.x_coord + b.x_coord) * 0.5, (a.y_coord + b.y_coord) * 0.5, (a.z_coord + b.z_coord) * 0.5));
    }
    fn spawnParticle(p: *anyopaque, name: []const u8, x: f64, y: f64, z: f64, dx: f64, dy: f64, dz: f64) void {
        from(p).print("p {s} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ name, bits(x), bits(y), bits(z), bits(dx), bits(dy), bits(dz) });
    }
    fn playSoundAtEntity(p: *anyopaque, _: *Entity, name: []const u8, volume: f32, pitch: f32) void {
        from(p).print("a {s} {x:0>8} {x:0>8};", .{ name, bits32(volume), bits32(pitch) });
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
var accepts: [2]bool = undefined;
var scene: Scene = undefined;

fn attack(e: *Entity, by: ?*Entity, damage: i32) bool {
    fake.print("h {} {d};", .{ by != null, damage });
    return accepts[if (e == &scene.targets[0].?.base) 0 else 1];
}

fn addStat(_: *Player, stat: ?*mc.StatBase, count: i32) void {
    fake.print("S {} {d};", .{ stat == mc.StatList.fishCaughtStat, count });
}

const Scene = struct {
    fish: ?*Fish = null,
    targets: [2]?*Sand = @splat(null),
    player: Player = .{},
    held: mc.ItemStack = .init(0, 0, 0),
    has_player: bool = false,

    fn clear(s: *Scene) void {
        if (s.fish) |f| f.destroy();
        for (s.targets) |t| if (t) |sand| sand.destroy();
        s.* = .{};
    }

    fn state(s: *Scene, r: *const fixture.Record, first: usize) !void {
        const f = s.fish.?;
        const e = &f.base;
        const b = e.bounding_box;
        try r.expectHashDoubles(first, &.{ e.pos_x, e.pos_y, e.pos_z, e.motion_x, e.motion_y, e.motion_z, b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z });
        const floats = [_]f32{ e.rotation_yaw, e.rotation_pitch, e.prev_rotation_yaw, e.prev_rotation_pitch, e.width, e.height, e.y_offset, e.y_size };
        var float_buf: [8]f32 = undefined;
        for (floats, fixture.parseArray(f32, r.rets[first + 1], &float_buf)) |actual, expected| {
            try std.testing.expectEqual(bits32(expected), bits32(actual));
        }
        const bobber: i32 = if (f.bobber == null) -1 else if (f.bobber == &s.targets[0].?.base) 0 else 1;
        const ints = [_]i32{ f.x_tile, f.y_tile, f.z_tile, f.in_tile, @intFromBool(f.in_ground), f.shake, f.ticks_in_ground, f.ticks_in_air, f.ticks_catchable, f.field_6388_l, @intFromBool(e.is_dead), @intFromBool(e.on_ground), @intFromBool(e.is_collided_horizontally), bobber, @intFromBool(s.has_player and s.player.fish_entity == f), @intFromBool(e.ignore_frustum_check) };
        var int_buf: [16]i32 = undefined;
        try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[first + 2], &int_buf), &ints);
        const t = &s.targets[0].?.base;
        const u = &s.targets[1].?.base;
        try r.expectHashDoubles(first + 3, &.{ t.motion_x, t.motion_y, t.motion_z, u.motion_x, u.motion_y, u.motion_z });
        try r.expectHashBytes(first + 4, fake.log.items);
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

test "fishing hooks behave as in b1.7.3" {
    try check(@embedFile("fixtures/EntityFish.tsv"));
}

pub fn check(records: []const u8) !void {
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
    var stat: mc.StatBase = .init(.base, 2025, "");
    const saved_stat = mc.StatList.fishCaughtStat;
    defer mc.StatList.fishCaughtStat = saved_stat;
    mc.StatList.fishCaughtStat = &stat;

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

    fake = .{ .world = .{ .rand = .init(0), .gpa = gpa } };
    defer fake.log.deinit(gpa);
    defer fake.world.colliding_bounding_boxes.deinit(gpa);
    fake.world.hooks = .{ .ptr = &fake, .vtable = &vtable };
    fake.world.chunk_provider = .{ .ptr = &fake, .vtable = &chunks };

    scene = .{};
    defer scene.clear();

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(records);
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        mc.AxisAlignedBB.clearBoundingBoxPool();
        if (r.is("new")) {
            scene.clear();
            fake.log.clearRetainingCapacity();
            const kind = r.arg(i32, 0);
            fake.salt = r.arg(i32, 1);
            fake.density = r.arg(i32, 2);
            fake.sea = r.arg(bool, 3);
            fake.world.multiplayer_world = r.arg(bool, 4);
            fake.world.singleplayer_world = r.arg(bool, 4);
            java.Math.random_source = .init(r.arg(i64, 5));
            const seed = r.arg(i64, 6);
            const x = r.arg(f64, 7);
            const y = r.arg(f64, 8);
            const z = r.arg(f64, 9);
            if (kind == 2) {
                const p = oop.cast(Entity, &scene.player);
                scene.has_player = true;
                scene.held = .init(mc.Items.id.fishingRod, 1, 0);
                scene.player.inventory.main_inventory[0] = &scene.held;
                scene.player.stat_hook = addStat;
                p.world_obj = &fake.world;
                p.pos_x = x;
                p.pos_y = y;
                p.pos_z = z;
                p.y_offset = 1.62;
                p.rotation_yaw = r.arg(f32, 10);
                p.rotation_pitch = r.arg(f32, 11);
            }
            chooseUnseeded(seed);
            scene.fish = switch (kind) {
                0 => Fish.initWorld(&fake.world),
                1 => Fish.initAt(&fake.world, x, y, z),
                else => Fish.init(&fake.world, &scene.player),
            };
            if (kind != 2) scene.fish.?.base.rand = .init(seed);

            var at_buf: [6]f64 = undefined;
            const at = fixture.parseArray(f64, r.args[12], &at_buf);
            fake.near_len = 0;
            for (0..2) |i| {
                const sand = Sand.create(&fake.world, at[i * 3], at[i * 3 + 1], at[i * 3 + 2], 12);
                sand.base.attack_hook = attack;
                scene.targets[i] = sand;
                accepts[i] = r.arg(bool, 13 + i);
                if (r.arg(bool, 15 + i)) {
                    fake.near[fake.near_len] = &sand.base;
                    fake.near_len += 1;
                }
            }
            try scene.state(r, 0);
            continue;
        }

        const f = scene.fish.?;
        const e = &f.base;
        if (r.is("onUpdate")) {
            oop.virtual(Entity, "onUpdate", e, .{});
            try scene.state(r, 0);
        } else if (r.is("setVelocity")) {
            oop.virtual(Entity, "setVelocity", e, .{ r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2) });
            try scene.state(r, 0);
        } else if (r.is("motion")) {
            e.motion_x = r.arg(f64, 0);
            e.motion_y = r.arg(f64, 1);
            e.motion_z = r.arg(f64, 2);
            try scene.state(r, 0);
        } else if (r.is("turned")) {
            e.rotation_yaw = r.arg(f32, 0);
            e.rotation_pitch = r.arg(f32, 1);
            try scene.state(r, 0);
        } else if (r.is("setPositionAndRotation2")) {
            oop.virtual(Entity, "setPositionAndRotation2", e, .{ r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f32, 3), r.arg(f32, 4), r.arg(i32, 5) });
            try scene.state(r, 0);
        } else if (r.is("func_4042_a")) {
            e.rand = .init(r.arg(i64, 5));
            f.func_4042_a(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f32, 3), r.arg(f32, 4));
            try scene.state(r, 0);
        } else if (r.is("targetDead")) {
            scene.targets[@intCast(r.arg(i32, 0))].?.base.is_dead = r.arg(bool, 1);
            try scene.state(r, 0);
        } else if (r.is("ticks")) {
            f.ticks_in_ground = r.arg(i32, 0);
            f.ticks_catchable = r.arg(i32, 1);
            f.shake = r.arg(i32, 2);
            try scene.state(r, 0);
        } else if (r.is("player")) {
            const what = r.arg(i32, 0);
            const p = oop.cast(Entity, &scene.player);
            scene.held = .init(if (what == 1) mc.Items.id.stick else mc.Items.id.fishingRod, 1, 0);
            scene.player.inventory.main_inventory[0] = if (what == 0) null else &scene.held;
            p.is_dead = what == 2;
            p.pos_x = r.arg(f64, 1);
            p.pos_y = r.arg(f64, 2);
            p.pos_z = r.arg(f64, 3);
            try scene.state(r, 0);
        } else if (r.is("catchFish")) {
            try r.expect(i32, 0, f.catchFish());
            try scene.state(r, 1);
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
        } else if (r.is("isInRangeToRenderDist")) {
            try r.expect(bool, 0, oop.virtual(Entity, "isInRangeToRenderDist", e, .{r.arg(f64, 0)}));
        } else if (r.is("getShadowSize")) {
            try r.expect(f32, 0, oop.virtual(Entity, "getShadowSize", e, .{}));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
