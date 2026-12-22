const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const Block = mc.Block;
const Chunk = mc.Chunk;
const ChunkCache = mc.ChunkCache;
const Material = mc.Material;
const TileEntity = mc.TileEntity;
const World = mc.World;

const gpa = std.testing.allocator;

const ids = [_]i8{ 0, 0, 0, 0, 1, 3, 20, 44, 53, 60, 67, 18, 8, 79, 50 };

const Harness = struct {
    world: World = .{ .rand = .init(0) },
    provider: mc.WorldProvider = .{},
    seed: i64 = 0,
    chunks: std.ArrayList(*Chunk) = .empty,
    tiles: std.ArrayList(*TileEntity) = .empty,
    log: std.ArrayList(u8) = .empty,
    vtable: World.LightHooks.VTable = undefined,

    fn clear(h: *Harness) void {
        for (h.chunks.items) |c| c.deinit();
        h.chunks.clearRetainingCapacity();
        for (h.tiles.items) |t| t.destroy(gpa);
        h.tiles.clearRetainingCapacity();
        h.log.clearRetainingCapacity();
    }

    fn deinit(h: *Harness) void {
        h.clear();
        h.chunks.deinit(gpa);
        h.tiles.deinit(gpa);
        h.log.deinit(gpa);
    }

    fn getChunk(p: *anyopaque, x: i32, z: i32) *Chunk {
        const h: *Harness = @ptrCast(@alignCast(p));
        return h.makeChunk(x, z) catch @panic("chunk");
    }

    fn makeChunk(h: *Harness, x: i32, z: i32) !*Chunk {
        for ([_]i32{ x, z }) |v| {
            var b: [4]u8 = undefined;
            std.mem.writeInt(i32, &b, v, .big);
            try h.log.appendSlice(gpa, &b);
        }
        var r: java.Random = .init(h.seed ^ (@as(i64, x) *% 341873128712 +% @as(i64, z) *% 132897987541));
        const blocks = try gpa.alloc(i8, 32768);
        for (blocks) |*b| b.* = ids[@intCast(r.nextIntBound(ids.len))];
        const c = try Chunk.initBlocks(gpa, &h.world, blocks, x, z);
        try h.chunks.append(gpa, c);
        r.nextBytes(@ptrCast(c.data.data));
        r.nextBytes(@ptrCast(c.skylight_map.data));
        r.nextBytes(@ptrCast(c.blocklight_map.data));
        c.blocks[5 << 11 | 6 << 7 | 70] = 52;
        const tile = &(try mc.TileEntityMobSpawner.init(gpa)).base;
        try h.tiles.append(gpa, tile);
        try c.setChunkBlockTileEntity(5, 70, 6, tile);
        return c;
    }
};

fn material(m: *Material) i32 {
    if (m == Material.air) return 0;
    var i: usize = 1;
    while (Block.blocksList[i] == null or Block.blocksList[i].?.block_material != m) i += 1;
    return @intCast(i);
}

test "a chunk cache reads blocks and light as b1.7.3 does" {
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
    Material.clinit();
    mc.Blocks.clinit();

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var h: Harness = .{};
    defer h.deinit();
    h.vtable.getChunkFromChunkCoords = Harness.getChunk;
    h.world.light_hooks = .{ .ptr = &h, .vtable = &h.vtable };
    h.world.provider = &h.provider;
    for (&h.provider.light_brightness_table, 0..) |*v, i| v.* = @as(f32, @floatFromInt(i)) * 0.5 + 0.25;

    var cache: ?ChunkCache = null;
    defer if (cache) |*c| c.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/ChunkCache.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            if (cache) |*c| c.deinit(gpa);
            cache = null;
            h.clear();
            h.seed = r.arg(i64, 0);
            cache = try .init(gpa, &h.world, r.arg(i32, 1), 0, r.arg(i32, 2), r.arg(i32, 3), 127, r.arg(i32, 4));
            try r.expectHashBytes(0, h.log.items);
            continue;
        }
        const c = &cache.?;
        const x = r.arg(i32, 0);
        const y = r.arg(i32, 1);
        const z = r.arg(i32, 2);
        if (r.is("getBlockId")) {
            try r.expect(i32, 0, c.getBlockId(x, y, z));
            try r.expect(i32, 1, material(c.getBlockMaterial(x, y, z)));
            try r.expect(bool, 2, c.isBlockOpaqueCube(x, y, z));
            try r.expect(bool, 3, c.isBlockNormalCube(x, y, z));
        } else if (r.is("light")) {
            h.world.skylight_subtracted = r.arg(i32, 3);
            try r.expect(i32, 0, c.getLightValue(x, y, z));
            try r.expect(i32, 1, c.getLightValueExt(x, y, z, false));
            try r.expect(f32, 2, c.getBrightness(x, y, z, r.arg(i32, 4)));
            try r.expect(f32, 3, c.getLightBrightness(x, y, z));
            try r.expect(i32, 4, c.getBlockMetadata(x, y, z));
        } else if (r.is("getBlockTileEntity")) {
            const tile = c.getBlockTileEntity(x, y, z);
            try r.expect(bool, 0, tile != null);
            try r.expect(i32, 1, if (tile) |t| t.x_coord else 0);
            try r.expect(i32, 2, if (tile) |t| t.z_coord else 0);
        } else if (r.is("edge")) {
            h.world.skylight_subtracted = r.arg(i32, 3);
            try r.expect(i32, 0, c.getLightValueExt(x, y, z, false));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
