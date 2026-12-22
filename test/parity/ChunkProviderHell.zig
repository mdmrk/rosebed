const std = @import("std");

const java = @import("java");
const mc = @import("mc");
const Block = mc.Block;
const World = mc.World;

const fixture = @import("fixture.zig");

// Java's FakeWorld in the generator of this fixture.
const Ground = struct {
    gpa: std.mem.Allocator,
    salt: i32 = 0,
    reads: i32 = 0,
    sets: i32 = 0,
    log: i32 = 0,
    placed: std.AutoHashMapUnmanaged([3]i32, i32) = .empty,

    fn from(p: *anyopaque) *Ground {
        return @ptrCast(@alignCast(p));
    }

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const self = from(p);
        self.reads = ((self.reads *% 31 +% x) *% 31 +% y) *% 31 +% z;
        if (self.placed.get(.{ x, y, z })) |id| return id;
        const solid = ((x +% z) & 1) == 0 and @mod(y *% 3 +% x *% 5 +% self.salt *% (z +% 1), 4) != 0;
        return if (solid) 87 else 0;
    }

    fn set(p: *anyopaque, x: i32, y: i32, z: i32, id: i32) bool {
        const self = from(p);
        self.placed.put(self.gpa, .{ x, y, z }, id) catch @panic("OOM");
        self.sets += 1;
        self.log = (((self.log *% 31 +% x) *% 31 +% y) *% 31 +% z) *% 31 +% id;
        return true;
    }

    fn getFullBlockLightValue(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        return @mod(x +% y +% z +% from(p).salt, 15);
    }
};

test "the Nether is generated and decorated like b1.7.3" {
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

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var ground: Ground = .{ .gpa = gpa };
    defer ground.placed.deinit(gpa);
    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = Ground.getBlockId;
    vtable.setBlock = Ground.set;
    vtable.setBlockWithNotify = Ground.set;
    vtable.getFullBlockLightValue = Ground.getFullBlockLightValue;
    var world: World = .{ .rand = .init(0), .hooks = .{ .ptr = &ground, .vtable = &vtable } };
    const provider = try gpa.create(mc.ChunkProviderHell);
    defer gpa.destroy(provider);
    var blocks: [32768]i8 = undefined;

    var it = fixture.iter(@embedFile("fixtures/ChunkProviderHell.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("init")) {
            provider.init(&world, r.arg(i64, 0));
            try r.expect(i64, 0, provider.hell_rng.nextLong());
        } else if (r.is("constants")) {
            try r.expect(bool, 0, provider.chunkExists(0, 0));
            try r.expect(bool, 1, provider.saveChunks(true, null));
            try r.expect(bool, 2, provider.unload100OldestChunks());
            try r.expect(bool, 3, provider.canSave());
            try r.expect([]const u8, 4, provider.makeString());
        } else if (r.is("noiseField")) {
            var field: [5 * 17 * 5]f64 = undefined;
            provider.initializeNoiseField(&field, r.arg(i32, 0), 0, r.arg(i32, 1), 5, 17, 5);
            try r.expectHashDoubles(0, &field);
        } else if (r.is("generateTerrain")) {
            @memset(&blocks, 0);
            provider.generateTerrain(r.arg(i32, 0), r.arg(i32, 1), &blocks);
            try r.expectHashBytes(0, @ptrCast(&blocks));
        } else if (r.is("replaceSurface")) {
            // `blocks` still holds the terrain of the record before.
            const seed = r.arg(i64, 2);
            if (r.arg(bool, 3)) {
                var s: java.Random = .init(seed +% 1);
                for (&blocks) |*b| {
                    const n = s.nextIntBound(16);
                    b.* = if (n == 0) 0 else if (n == 1) 11 else 87;
                }
            }
            provider.hell_rng.setSeed(seed);
            provider.replaceSurface(r.arg(i32, 0), r.arg(i32, 1), &blocks);
            try r.expectHashBytes(0, @ptrCast(&blocks));
            try r.expect(i64, 1, provider.hell_rng.nextLong());
        } else if (r.is("populate")) {
            ground.salt = r.arg(i32, 3);
            ground.reads = 0;
            ground.sets = 0;
            ground.log = 0;
            ground.placed.clearRetainingCapacity();
            provider.hell_rng.setSeed(r.arg(i64, 2));
            provider.populate(undefined, r.arg(i32, 0), r.arg(i32, 1));
            try r.expect(i32, 0, ground.reads);
            try r.expect(i32, 1, ground.sets);
            try r.expect(i32, 2, ground.log);
            try r.expect(bool, 3, mc.BlockSand.fall_instantly);
            try r.expect(i64, 4, provider.hell_rng.nextLong());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
