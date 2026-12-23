const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Block = mc.Block;
const Entity = mc.Entity;
const World = mc.World;

const gpa = std.testing.allocator;
const palette = [_]i32{ 1, 3, 4, 5, 7, 49, 20, 53, 35, 46, 18, 12, 9, 50 };

fn noise(x: i32, y: i32, z: i32, salt: i32) i32 {
    var h = (x *% 73428767) ^ (y *% 9122713) ^ (z *% 42317861) ^ (salt *% 1234577);
    h ^= java.int.iushr(h, 13);
    h *%= 0x5bd1e995;
    h ^= java.int.iushr(h, 15);
    return h;
}

// Java's doubleToLongBits: one NaN.
fn bits(v: f64) u64 {
    return if (std.math.isNan(v)) 0x7ff8000000000000 else @bitCast(v);
}

var fake: FakeWorld = undefined;

const FakeWorld = struct {
    world: World,
    salt: i32,
    density: i32,
    edits: std.AutoHashMapUnmanaged([3]i32, i32) = .empty,
    log: std.ArrayList(u8) = .empty,
    entities: [5]Entity = undefined,
    found: [5]*Entity = undefined,
    count: usize = 0,

    fn print(w: *FakeWorld, comptime fmt: []const u8, args: anytype) void {
        w.log.print(gpa, fmt, args) catch @panic("oom");
    }

    fn from(p: *anyopaque) *FakeWorld {
        return @ptrCast(@alignCast(p));
    }

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const w = from(p);
        if (w.edits.get(.{ x, y, z })) |id| return id;
        const h = noise(x, y, z, w.salt);
        return if (@mod(h, 10) < w.density) palette[@intCast(@mod(h >> 8, @as(i32, palette.len)))] else 0;
    }

    fn getBlockMetadata(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const w = from(p);
        return if (w.edits.contains(.{ x, y, z })) 0 else @mod(noise(x, y, z, w.salt) >> 4, 4);
    }

    fn setBlockWithNotify(p: *anyopaque, x: i32, y: i32, z: i32, id: i32) bool {
        const w = from(p);
        w.print("s {d} {d} {d} {d};", .{ x, y, z, id });
        w.edits.put(gpa, .{ x, y, z }, id) catch @panic("oom");
        return true;
    }

    fn spawnParticle(p: *anyopaque, n: []const u8, a: f64, b: f64, c: f64, d: f64, e: f64, f: f64) void {
        from(p).print("p {s} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ n, bits(a), bits(b), bits(c), bits(d), bits(e), bits(f) });
    }

    fn playSoundEffect(p: *anyopaque, x: f64, y: f64, z: f64, n: []const u8, v: f32, pitch: f32) void {
        from(p).print("a {x:0>16} {x:0>16} {x:0>16} {s} {x:0>8} {x:0>8};", .{ bits(x), bits(y), bits(z), n, @as(u32, @bitCast(v)), @as(u32, @bitCast(pitch)) });
    }

    fn entityJoinedWorld(p: *anyopaque, entity: *Entity) bool {
        const w = from(p);
        const at = .{ bits(entity.pos_x), bits(entity.pos_y), bits(entity.pos_z) };
        switch (entity.kind) {
            .item => {
                const item = oop.cast(mc.EntityItem, entity);
                w.print("j item {d} {d} {d} ", .{ item.item.item_id, item.item.stack_size, item.item.item_damage });
                w.print("{x:0>16} {x:0>16} {x:0>16};", at);
                std.heap.smp_allocator.destroy(item);
            },
            .tnt_primed => {
                w.print("j EntityTNTPrimed ", .{});
                w.print("{x:0>16} {x:0>16} {x:0>16};", at);
                std.heap.smp_allocator.destroy(oop.cast(Entity.Kind.tnt_primed.Type(), entity));
            },
            else => @panic("unexpected entity"),
        }
        return true;
    }

    fn rayTraceBlocks(p: *anyopaque, a: mc.Vec3D, b: mc.Vec3D, liquids: bool) ?mc.MovingObjectPosition {
        const w = from(p);
        std.debug.assert(!liquids);
        w.print("t {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ bits(a.x_coord), bits(a.y_coord), bits(a.z_coord), bits(b.x_coord), bits(b.y_coord), bits(b.z_coord) });
        const h = noise(java.int.d2i(@floor(a.x_coord * 3)), java.int.d2i(@floor(a.y_coord * 3)), java.int.d2i(@floor(a.z_coord * 3)), w.salt);
        // Only whether there is a hit matters to the caller.
        return if (@mod(h, 3) == 0) std.mem.zeroes(mc.MovingObjectPosition) else null;
    }

    fn getEntities(p: *anyopaque, skip: ?*Entity, b: *mc.AxisAlignedBB) []const *Entity {
        const w = from(p);
        w.print("q {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16} {x:0>16};", .{ bits(b.min_x), bits(b.min_y), bits(b.min_z), bits(b.max_x), bits(b.max_y), bits(b.max_z) });
        var n: usize = 0;
        for (w.entities[0..w.count]) |*e| {
            if (e == skip) continue;
            w.found[n] = e;
            n += 1;
        }
        return w.found[0..n];
    }

    fn attack(e: *Entity, by: ?*Entity, damage: i32) bool {
        fake.print("h {d} {d} {d};", .{ e.entity_id, if (by) |b| b.entity_id else -1, damage });
        return true;
    }
};

test "explosions destroy, hurt and drop like the real game's" {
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
    vtable.getBlockId = FakeWorld.getBlockId;
    vtable.getBlockMetadata = FakeWorld.getBlockMetadata;
    vtable.setBlockWithNotify = FakeWorld.setBlockWithNotify;
    vtable.spawnParticle = FakeWorld.spawnParticle;
    vtable.playSoundEffect = FakeWorld.playSoundEffect;
    vtable.entityJoinedWorld = FakeWorld.entityJoinedWorld;
    vtable.rayTraceBlocks_do = FakeWorld.rayTraceBlocks;
    vtable.getEntitiesWithinAABBExcludingEntity = FakeWorld.getEntities;

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/Explosion.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        const salt = r.arg(i32, 0);
        const x = r.arg(f64, 2);
        const y = r.arg(f64, 3);
        const z = r.arg(f64, 4);
        const size = r.arg(f32, 5);
        const flags = r.arg(i32, 6);
        var pos_buf: [15]f64 = undefined;
        const pos = fixture.parseArray(f64, r.args[7], &pos_buf);

        fake = .{ .world = .{ .rand = .init(salt + 1) }, .salt = salt, .density = r.arg(i32, 1), .count = pos.len / 3 };
        defer fake.edits.deinit(gpa);
        defer fake.log.deinit(gpa);
        fake.world.hooks = .{ .ptr = &fake, .vtable = &vtable };
        fake.world.multiplayer_world = (flags & 2) != 0;
        fake.world.singleplayer_world = fake.world.multiplayer_world;
        for (fake.entities[0..fake.count], 0..) |*e, i| {
            e.* = .{ .entity_id = @intCast(i), .attack_hook = FakeWorld.attack };
            e.setPosition(pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2]);
        }
        const exploder: ?*Entity = if ((flags & 4) != 0 and fake.count > 0) &fake.entities[0] else null;

        if (r.is("explode")) {
            var e: mc.Explosion = .init(&fake.world, exploder, x, y, z, size);
            defer e.deinit(gpa);
            e.is_flaming = (flags & 1) != 0;
            e.explosion_rng.setSeed(salt + 2);
            try e.doExplosionA(gpa);
            var set: std.ArrayList(u8) = .empty;
            defer set.deinit(gpa);
            var nodes = e.destroyed_block_positions.iterator();
            while (nodes.next()) |n| try set.print(gpa, "{d} {d} {d};", .{ n.key.x, n.key.y, n.key.z });
            try r.expect(i32, 0, @intCast(e.destroyed_block_positions.count()));
            try r.expectHashBytes(1, set.items);
            try e.doExplosionB(gpa, (flags & 8) == 0);
            for (fake.entities[0..fake.count]) |t| fake.print("m {x:0>16} {x:0>16} {x:0>16};", .{ bits(t.motion_x), bits(t.motion_y), bits(t.motion_z) });
            try r.expectHashBytes(2, fake.log.items);
            try r.expect(i64, 3, @intCast(fake.world.rand.seed));
            try r.expect(i64, 4, @intCast(e.explosion_rng.seed));
            try r.expect(f32, 5, e.explosion_size);
        } else if (r.is("newExplosion")) {
            fake.world.rand = .init(salt + 3);
            fake.world.newExplosion(exploder, x, y, z, size, false);
            try r.expectHashBytes(0, fake.log.items);
            try r.expect(i64, 1, @intCast(fake.world.rand.seed));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
