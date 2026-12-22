const std = @import("std");

const java = @import("java");
const mc = @import("mc");
const Block = mc.Block;
const ChunkBlockMap = mc.ChunkBlockMap;

const fixture = @import("fixture.zig");

test "unknown block ids are cleared to air like b1.7.3" {
    const gpa = std.testing.allocator;
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Blocks.clinit();

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/ChunkBlockMap.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("one")) {
            var one = [_]i8{java.int.i2b(r.arg(i32, 0))};
            ChunkBlockMap.removeUnknownBlocks(&one);
            try r.expect(i32, 0, one[0]);
        } else if (r.is("array")) {
            const blocks = try gpa.alloc(i8, @intCast(r.arg(i32, 1)));
            defer gpa.free(blocks);
            var random: java.Random = .init(r.arg(i64, 0));
            random.nextBytes(blocks);
            ChunkBlockMap.removeUnknownBlocks(blocks);
            try r.expectHashBytes(0, std.mem.sliceAsBytes(blocks));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
