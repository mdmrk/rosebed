const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Block = mc.Block;
const Chunk = mc.Chunk;
const EnumSkyBlock = mc.EnumSkyBlock;
const MetadataChunkBlock = mc.MetadataChunkBlock;
const World = mc.World;

const gpa = std.testing.allocator;

const ids = [_]i32{ 0, 0, 0, 0, 1, 3, 20, 44, 50, 89, 8, 10, 18, 79 };

fn hash(x: i32, y: i32, z: i32, salt: i32) u32 {
    var h: u32 = @bitCast((x *% 73856093) ^ (y *% 19349663) ^ (z *% 83492791) ^ salt);
    h ^= h >> 13;
    h *%= 0x5bd1e995;
    h ^= h >> 15;
    return h >> 1;
}

const Harness = struct {
    world: World = .{ .rand = .init(0) },
    chunk: *Chunk = undefined,
    seed: i32 = 0,
    light: std.AutoHashMapUnmanaged([4]i32, i32) = .empty,
    log: std.ArrayList(u8) = .empty,
    vtable: World.Hooks.VTable = undefined,
    light_vtable: World.LightHooks.VTable = undefined,

    fn from(p: *anyopaque) *Harness {
        return @ptrCast(@alignCast(p));
    }

    fn note(h: *Harness, values: []const i32) void {
        for (values) |v| {
            var b: [4]u8 = undefined;
            std.mem.writeInt(i32, &b, v, .big);
            h.log.appendSlice(gpa, &b) catch @panic("OOM");
        }
    }

    fn checkChunksExist(p: *anyopaque, a: i32, b: i32, c: i32, d: i32, e: i32, f: i32) bool {
        const h = from(p);
        h.note(&.{ 1, a, b, c, d, e, f });
        return hash(a >> 4, 0, c >> 4, h.seed) % 5 != 0;
    }

    fn getChunk(p: *anyopaque, x: i32, z: i32) *Chunk {
        const h = from(p);
        h.note(&.{ 2, x, z });
        return h.chunk;
    }

    fn getSavedLightValue(p: *anyopaque, kind: EnumSkyBlock, x: i32, y: i32, z: i32) i32 {
        const h = from(p);
        const k: i32 = @backingInt(kind);
        h.note(&.{ 3, k, x, y, z });
        return h.light.get(.{ k, x, y, z }) orelse @intCast(hash(x, y, z, h.seed +% k) % 16);
    }

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const h = from(p);
        h.note(&.{ 4, x, y, z });
        return ids[hash(x, y, z, h.seed +% 7) % ids.len];
    }

    fn canSeeSky(p: *anyopaque, x: i32, y: i32, z: i32) bool {
        const h = from(p);
        h.note(&.{ 5, x, y, z });
        return hash(x, y, z, h.seed +% 11) % 3 == 0;
    }

    fn setLightValue(p: *anyopaque, kind: EnumSkyBlock, x: i32, y: i32, z: i32, v: i32) void {
        const h = from(p);
        const k: i32 = @backingInt(kind);
        h.note(&.{ 6, k, x, y, z, v });
        h.light.put(gpa, .{ k, x, y, z }, v) catch @panic("OOM");
    }

    fn propagate(p: *anyopaque, kind: EnumSkyBlock, x: i32, y: i32, z: i32, v: i32) void {
        from(p).note(&.{ 7, @backingInt(kind), x, y, z, v });
    }
};

test "light updates and box merging are those of b1.7.3" {
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.opaqueCubeLookup = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightOpacity = @splat(0);
    Block.canBlockGrass = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var h: Harness = .{};
    defer h.light.deinit(gpa);
    defer h.log.deinit(gpa);
    h.chunk = try Chunk.init(gpa, &h.world, 0, 0);
    defer h.chunk.deinit();
    h.vtable.checkChunksExist = Harness.checkChunksExist;
    h.vtable.getSavedLightValue = Harness.getSavedLightValue;
    h.vtable.getBlockId = Harness.getBlockId;
    h.light_vtable = .{
        .getChunkFromChunkCoords = Harness.getChunk,
        .canExistingBlockSeeTheSky = Harness.canSeeSky,
        .setLightValue = Harness.setLightValue,
        .neighborLightPropagationChanged = Harness.propagate,
    };
    h.world.hooks = .{ .ptr = &h, .vtable = &h.vtable };
    h.world.light_hooks = .{ .ptr = &h, .vtable = &h.light_vtable };

    var it = fixture.iter(@embedFile("fixtures/MetadataChunkBlock.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("update")) {
            h.seed = r.arg(i32, 0);
            h.light.clearRetainingCapacity();
            h.log.clearRetainingCapacity();
            var m: MetadataChunkBlock = .init(EnumSkyBlock.values()[@intCast(r.arg(i32, 1))], r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5), r.arg(i32, 6), r.arg(i32, 7));
            m.updateLight(&h.world);
            try r.expectHashBytes(0, h.log.items);
            try r.expect(i32, 1, m.min_y);
            try r.expect(i32, 2, m.max_y);
        } else if (r.is("expand")) {
            var bb: [6]i32 = undefined;
            var qb: [6]i32 = undefined;
            const b = fixture.parseArray(i32, r.args[0], &bb);
            const q = fixture.parseArray(i32, r.args[1], &qb);
            var m: MetadataChunkBlock = .init(.sky, b[0], b[1], b[2], b[3], b[4], b[5]);
            try r.expect(bool, 0, m.expand(q[0], q[1], q[2], q[3], q[4], q[5]));
            var eb: [6]i32 = undefined;
            const got = [_]i32{ m.min_x, m.min_y, m.min_z, m.max_x, m.max_y, m.max_z };
            try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[1], &eb), &got);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
