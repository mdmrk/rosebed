const std = @import("std");

const java = @import("java");
const mc = @import("mc");
const Block = mc.Block;
const World = mc.World;
const WorldChunkManager = mc.WorldChunkManager;

const Sky = @import("ChunkProviderSky.zig");
const fixture = @import("fixture.zig");
const Ground = Sky.Ground;
const Biome = mc.WorldChunkManager.BiomeGenBase;
const biomeAt = @import("WorldChunkManager.zig").biomeAt;

test "the overworld is generated and decorated like b1.7.3" {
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
    var world: World = .{ .rand = .init(1), .hell_world = false, .hooks = .{ .ptr = &g, .vtable = &vtable } };
    const provider = try gpa.create(mc.ChunkProviderGenerate);
    defer gpa.destroy(provider);
    provider.init(&world, 0);
    defer provider.deinit(gpa);
    var blocks: [32768]i8 = undefined;

    var it = fixture.iter(@embedFile("fixtures/ChunkProviderGenerate.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("init")) {
            provider.deinit(gpa);
            provider.init(&world, r.arg(i64, 0));
            try r.expect(i64, 0, provider.rand.nextLong());
        } else if (r.is("constants")) {
            try r.expect(bool, 0, provider.chunkExists(0, 0));
            try r.expect(bool, 1, provider.saveChunks(true, null));
            try r.expect(bool, 2, provider.unload100OldestChunks());
            try r.expect(bool, 3, provider.canSave());
            try r.expect([]const u8, 4, provider.makeString());
        } else if (r.is("noiseField") or r.is("generateTerrain")) {
            var manager: mc.WorldChunkManagerHell = .init(gpa, Biome.plains, 0.5, 0.0);
            defer manager.base.deinit();
            manager.base.temperature = try gpa.alloc(f64, 256);
            manager.base.humidity = try gpa.alloc(f64, 256);
            var s: java.Random = .init(r.arg(i64, 2));
            Sky.climate(&s, manager.base.temperature);
            Sky.climate(&s, manager.base.humidity);
            g.manager = &manager.base;
            if (r.is("noiseField")) {
                var field: [5 * 17 * 5]f64 = undefined;
                provider.initializeNoiseField(&field, r.arg(i32, 0), 0, r.arg(i32, 1), 5, 17, 5);
                try r.expectHashDoubles(0, &field);
            } else {
                @memset(&blocks, 0);
                provider.generateTerrain(r.arg(i32, 0), r.arg(i32, 1), &blocks, manager.base.temperature);
                try r.expectHashBytes(0, @ptrCast(&blocks));
            }
        } else if (r.is("replaceBlocksForBiome")) {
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
            provider.rand.setSeed(seed);
            provider.replaceBlocksForBiome(r.arg(i32, 0), r.arg(i32, 1), &blocks, &biomes);
            try r.expectHashBytes(0, @ptrCast(&blocks));
            try r.expect(i64, 1, provider.rand.nextLong());
        } else if (r.is("populate")) {
            var manager: mc.WorldChunkManagerHell = .init(gpa, biomeAt(r.arg(i32, 4)), r.arg(f64, 5), 0.5);
            defer manager.base.deinit();
            g.manager = &manager.base;
            g.clear();
            g.salt = r.arg(i32, 3);
            world.random_seed = r.arg(i64, 2);
            world.scheduled_updates_are_immediate = false;
            provider.populate(undefined, r.arg(i32, 0), r.arg(i32, 1));
            try r.expect(i32, 0, g.reads);
            try r.expect(i32, 1, g.sets);
            try r.expect(i32, 2, g.log);
            try r.expect(bool, 3, mc.BlockSand.fall_instantly);
            try r.expect(i64, 4, provider.rand.nextLong());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
