const std = @import("std");

const java = @import("java");
const oop = java.oop;
const mc = @import("mc");
const Block = mc.Block;
const World = mc.World;
const TileEntity = mc.TileEntity;
const WorldChunkManager = mc.WorldChunkManager;

const fixture = @import("fixture.zig");

// Java's FakeWorld in the generator of this fixture.
pub const Ground = struct {
    gpa: std.mem.Allocator,
    arena: std.mem.Allocator,
    manager: *WorldChunkManager = undefined,
    salt: i32 = 0,
    // Some columns are empty, full to the top, or end in ice or in a flower, and a top is what World calls one.
    odd: bool = false,
    reads: i32 = 0,
    sets: i32 = 0,
    log: i32 = 0,
    placed: std.AutoHashMapUnmanaged([3]i32, i32) = .empty,
    metas: std.AutoHashMapUnmanaged([3]i32, i32) = .empty,
    tiles: std.AutoHashMapUnmanaged([3]i32, *TileEntity) = .empty,

    fn from(p: *anyopaque) *Ground {
        return @ptrCast(@alignCast(p));
    }

    fn ground(self: *Ground, x: i32, y: i32, z: i32) i32 {
        if (y < 0 or y > 127) return 0;
        if (self.odd) switch (@mod(x *% 5 +% z *% 3 +% self.salt, 9)) {
            0 => return 0,
            1 => return if (y < 127) 1 else 0,
            2 => return 1,
            3 => return if (y < 70) 1 else if (y == 70) 79 else 0,
            4 => return if (y < 70) 1 else if (y == 70) 2 else if (y == 71) 38 else 0,
            5 => return if (y < 64) 1 else 0,
            else => {},
        };
        const h = 56 + @mod(x *% 3 +% z *% 5 +% self.salt, 9) + @mod((x >> 3) + (z >> 2), 7);
        if (y > h) return if (y <= 61) 9 else 0;
        if (y == h) return if (@mod(self.salt +% (x >> 4), 3) == 0) 12 else 2;
        if (y >= h - 3) return 3;
        return if (@mod(y, 2) == 0 and @mod(x *% 7 +% y *% 11 +% z *% 13 +% self.salt, 17) == 0) 0 else 1;
    }

    fn peek(self: *Ground, x: i32, y: i32, z: i32) i32 {
        return self.placed.get(.{ x, y, z }) orelse self.ground(x, y, z);
    }

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const self = from(p);
        self.reads = ((self.reads *% 31 +% x) *% 31 +% y) *% 31 +% z;
        return self.peek(x, y, z);
    }

    fn note(self: *Ground, a: i32, b: i32, c: i32, d: i32, e: i32) void {
        self.sets += 1;
        self.log = ((((self.log *% 31 +% a) *% 31 +% b) *% 31 +% c) *% 31 +% d) *% 31 +% e;
    }

    fn put(self: *Ground, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
        self.placed.put(self.gpa, .{ x, y, z }, id) catch @panic("OOM");
        self.metas.put(self.gpa, .{ x, y, z }, meta) catch @panic("OOM");
        const tile: ?*TileEntity = if (id == 54)
            &(mc.TileEntityChest.init(self.arena) catch @panic("OOM")).base
        else if (id == 52)
            &(mc.TileEntityMobSpawner.init(self.arena) catch @panic("OOM")).base
        else
            null;
        if (tile) |t| self.tiles.put(self.gpa, .{ x, y, z }, t) catch @panic("OOM");
        self.note(x, y, z, id, meta);
        return true;
    }

    fn getBlockMetadata(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return from(p).metas.get(.{ x, y, z }) orelse 0;
    }

    fn getBlockTileEntity(p: *anyopaque, x: i32, y: i32, z: i32) ?*TileEntity {
        return from(p).tiles.get(.{ x, y, z });
    }

    fn set(p: *anyopaque, x: i32, y: i32, z: i32, id: i32) bool {
        return from(p).put(x, y, z, id, 0);
    }

    fn setAndMetadata(p: *anyopaque, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
        return from(p).put(x, y, z, id, meta);
    }

    fn setBlockMetadata(p: *anyopaque, x: i32, y: i32, z: i32, meta: i32) bool {
        const self = from(p);
        self.metas.put(self.gpa, .{ x, y, z }, meta) catch @panic("OOM");
        self.note(x, y, z, -1, meta);
        return true;
    }

    fn setBlockMetadataWithNotify(p: *anyopaque, x: i32, y: i32, z: i32, meta: i32) void {
        _ = setBlockMetadata(p, x, y, z, meta);
    }

    fn notifyBlocksOfNeighborChange(_: *anyopaque, _: i32, _: i32, _: i32, _: i32) void {}
    fn markBlocksDirty(_: *anyopaque, _: i32, _: i32, _: i32, _: i32, _: i32, _: i32) void {}
    fn markBlockNeedsUpdate(_: *anyopaque, _: i32, _: i32, _: i32) void {}
    fn playSoundEffect(_: *anyopaque, _: f64, _: f64, _: f64, _: []const u8, _: f32, _: f32) void {}
    fn spawnParticle(_: *anyopaque, _: []const u8, _: f64, _: f64, _: f64, _: f64, _: f64, _: f64) void {}

    fn scheduleBlockUpdate(p: *anyopaque, x: i32, y: i32, z: i32, id: i32, delay: i32) void {
        from(p).note(x, y, z, id, delay);
    }

    fn light(p: *anyopaque, x: i32, y: i32, z: i32, n: i32) i32 {
        return @mod(x +% y +% z +% from(p).salt, n);
    }

    fn getBlockLightValue(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return light(p, x, y, z, 16);
    }

    fn getFullBlockLightValue(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return light(p, x, y, z, 15);
    }

    fn getSavedLightValue(p: *anyopaque, _: mc.EnumSkyBlock, x: i32, y: i32, z: i32) i32 {
        return light(p, x, y, z, 3);
    }

    fn canBlockSeeTheSky(p: *anyopaque, x: i32, y: i32, z: i32) bool {
        return light(p, x, y, z, 2) == 0;
    }

    fn checkChunksExist(_: *anyopaque, _: i32, _: i32, _: i32, _: i32, _: i32, _: i32) bool {
        return true;
    }

    fn top(self: *Ground, x: i32, z: i32) i32 {
        var y: i32 = 127;
        while (y > 0) : (y -= 1) {
            const id = self.peek(x, y, z);
            if (id == 0) continue;
            const material = Block.blocksList[@intCast(id)].?.block_material;
            if (!self.odd or oop.virtual(mc.Material, "getIsSolid", material, .{}) or oop.virtual(mc.Material, "getIsLiquid", material, .{})) return y + 1;
        }
        return -1;
    }

    fn scheduleLightingUpdate(p: *anyopaque, kind: mc.EnumSkyBlock, a: i32, b: i32, c: i32, d: i32, e: i32, f: i32) void {
        const self = from(p);
        self.note(a, b, c, d, e);
        self.note(f, @intFromBool(kind == .sky), 0, 0, 0);
    }

    fn findTopSolidBlock(p: *anyopaque, x: i32, z: i32) i32 {
        const self = from(p);
        self.note(x, 1, z, 0, 0);
        return self.top(x, z);
    }

    fn getHeightValue(p: *anyopaque, x: i32, z: i32) i32 {
        const self = from(p);
        self.note(x, 2, z, 0, 0);
        return self.top(x, z);
    }

    fn getWorldChunkManager(p: *anyopaque) *WorldChunkManager {
        return from(p).manager;
    }

    pub fn vtable() World.Hooks.VTable {
        var table: World.Hooks.VTable = undefined;
        table.getBlockId = getBlockId;
        table.getBlockMetadata = getBlockMetadata;
        table.getBlockTileEntity = getBlockTileEntity;
        table.setBlock = set;
        table.setBlockWithNotify = set;
        table.setBlockAndMetadata = setAndMetadata;
        table.setBlockAndMetadataWithNotify = setAndMetadata;
        table.setBlockMetadata = setBlockMetadata;
        table.setBlockMetadataWithNotify = setBlockMetadataWithNotify;
        table.notifyBlocksOfNeighborChange = notifyBlocksOfNeighborChange;
        table.markBlocksDirty = markBlocksDirty;
        table.markBlockNeedsUpdate = markBlockNeedsUpdate;
        table.scheduleBlockUpdate = scheduleBlockUpdate;
        table.playSoundEffect = playSoundEffect;
        table.spawnParticle = spawnParticle;
        table.getBlockLightValue = getBlockLightValue;
        table.getFullBlockLightValue = getFullBlockLightValue;
        table.getSavedLightValue = getSavedLightValue;
        table.canBlockSeeTheSky = canBlockSeeTheSky;
        table.checkChunksExist = checkChunksExist;
        table.findTopSolidBlock = findTopSolidBlock;
        table.getHeightValue = getHeightValue;
        table.getWorldChunkManager = getWorldChunkManager;
        return table;
    }

    pub fn clear(self: *Ground) void {
        self.reads = 0;
        self.sets = 0;
        self.log = 0;
        self.placed.clearRetainingCapacity();
        self.metas.clearRetainingCapacity();
        self.tiles.clearRetainingCapacity();
    }

    pub fn deinit(self: *Ground) void {
        self.placed.deinit(self.gpa);
        self.metas.deinit(self.gpa);
        self.tiles.deinit(self.gpa);
    }
};

pub fn climate(s: *java.Random, array: []f64) void {
    for (array) |*a| {
        const n = s.nextIntBound(20);
        a.* = if (n == 0) std.math.nan(f64) else if (n == 1) 0.0 else if (n == 2) 1.0 else s.nextDouble() * 2.0 - 0.5;
    }
}

const Biome = mc.WorldChunkManager.BiomeGenBase;
const biomeAt = @import("WorldChunkManager.zig").biomeAt;

test "the Sky is generated and decorated like b1.7.3" {
    if (mc.side != .client) return error.SkipZigTest;
    try check(@embedFile("fixtures/ChunkProviderSky.tsv"));
}

// Both sides write the same records, but only the client's provider has a name (makeString).
pub fn check(text: []const u8) !void {
    const gpa = std.testing.allocator;
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Material.clinit();
    mc.Blocks.clinit();
    Biome.clinit();

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var g: Ground = .{ .gpa = gpa, .arena = arena.allocator() };
    defer g.deinit();
    var vtable = Ground.vtable();
    var chunk_vtable: World.ChunkHooks.VTable = undefined;
    chunk_vtable.scheduleLightingUpdate = Ground.scheduleLightingUpdate;
    var world_provider: mc.WorldProvider = .init(gpa, .sky);
    var world: World = .{
        .rand = .init(1),
        .hell_world = false,
        .provider = &world_provider,
        .hooks = .{ .ptr = &g, .vtable = &vtable },
        .chunk_hooks = .{ .ptr = &g, .vtable = &chunk_vtable },
    };
    const provider = try gpa.create(mc.ChunkProviderSky);
    defer gpa.destroy(provider);
    provider.init(&world, 0);
    defer provider.deinit(gpa);
    var blocks: [32768]i8 = undefined;

    var it = fixture.iter(text);
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("init")) {
            provider.deinit(gpa);
            provider.init(&world, r.arg(i64, 0));
            try r.expect(i64, 0, provider.field_28087_j.nextLong());
        } else if (r.is("constants")) {
            try r.expect(bool, 0, provider.chunkExists(0, 0));
            try r.expect(bool, 1, provider.saveChunks(true, null));
            try r.expect(bool, 2, provider.unload100OldestChunks());
            try r.expect(bool, 3, provider.canSave());
            if (r.n_rets > 4) try r.expect([]const u8, 4, provider.makeString());
        } else if (r.is("noiseField") or r.is("generateTerrain")) {
            var manager: mc.WorldChunkManagerHell = .init(gpa, Biome.sky, 0.5, 0.0);
            defer manager.base.deinit();
            manager.base.temperature = try gpa.alloc(f64, 256);
            manager.base.humidity = try gpa.alloc(f64, 256);
            var s: java.Random = .init(r.arg(i64, 2));
            climate(&s, manager.base.temperature);
            climate(&s, manager.base.humidity);
            g.manager = &manager.base;
            if (r.is("noiseField")) {
                var field: [3 * 33 * 3]f64 = undefined;
                provider.initializeNoiseField(&field, r.arg(i32, 0), 0, r.arg(i32, 1), 3, 33, 3);
                try r.expectHashDoubles(0, &field);
            } else {
                @memset(&blocks, 0);
                provider.generateTerrain(r.arg(i32, 0), r.arg(i32, 1), &blocks);
                try r.expectHashBytes(0, @ptrCast(&blocks));
            }
        } else if (r.is("replaceSurface")) {
            // `blocks` still holds the terrain of the record before.
            const seed = r.arg(i64, 2);
            if (r.arg(bool, 3)) {
                var s: java.Random = .init(seed +% 1);
                for (&blocks) |*b| {
                    const n = s.nextIntBound(16);
                    b.* = if (n == 0) 0 else if (n == 1) 3 else 1;
                }
            }
            var pick: java.Random = .init(seed +% 2);
            var biomes: [256]*Biome = undefined;
            for (&biomes) |*b| b.* = biomeAt(pick.nextIntBound(13));
            provider.field_28087_j.setSeed(seed);
            provider.replaceSurface(r.arg(i32, 0), r.arg(i32, 1), &blocks, &biomes);
            try r.expectHashBytes(0, @ptrCast(&blocks));
            try r.expect(i64, 1, provider.field_28087_j.nextLong());
        } else if (r.is("chunk")) {
            var manager: mc.WorldChunkManagerHell = .init(gpa, biomeAt(r.arg(i32, 4)), 0.5, r.arg(f64, 5));
            defer manager.base.deinit();
            g.manager = &manager.base;
            g.clear();
            g.odd = true;
            g.salt = r.arg(i32, 3);
            world.random_seed = r.arg(i64, 2);
            const x = r.arg(i32, 0);
            const z = r.arg(i32, 1);
            const chunk = if (r.arg(bool, 6)) try provider.prepareChunk(gpa, x, z) else try provider.provideChunk(gpa, x, z);
            defer chunk.deinit();
            try r.expectHashBytes(0, @ptrCast(chunk.blocks));
            try r.expectHashBytes(1, @ptrCast(chunk.data.data));
            try r.expectHashBytes(2, @ptrCast(chunk.skylight_map.data));
            try r.expectHashBytes(3, @ptrCast(chunk.blocklight_map.data));
            try r.expectHashBytes(4, @ptrCast(chunk.height_map));
            try r.expect(i32, 5, chunk.lowest_block_height);
            try r.expect(i32, 6, chunk.x_position);
            try r.expect(i32, 7, chunk.z_position);
            try r.expect(bool, 8, chunk.is_modified);
            try r.expect(bool, 9, chunk.is_terrain_populated);
            try r.expect(i32, 10, g.sets);
            try r.expect(i32, 11, g.log);
            try r.expect(i64, 12, provider.field_28087_j.nextLong());
        } else if (r.is("populate") or r.is("populateOdd")) {
            var manager: mc.WorldChunkManagerHell = .init(gpa, biomeAt(r.arg(i32, 4)), r.arg(f64, 5), 0.5);
            defer manager.base.deinit();
            g.manager = &manager.base;
            g.clear();
            g.odd = r.is("populateOdd");
            g.salt = r.arg(i32, 3);
            world.random_seed = r.arg(i64, 2);
            world.scheduled_updates_are_immediate = false;
            provider.populate(undefined, r.arg(i32, 0), r.arg(i32, 1));
            try r.expect(i32, 0, g.reads);
            try r.expect(i32, 1, g.sets);
            try r.expect(i32, 2, g.log);
            try r.expect(bool, 3, mc.BlockSand.fall_instantly);
            try r.expect(i64, 4, provider.field_28087_j.nextLong());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
