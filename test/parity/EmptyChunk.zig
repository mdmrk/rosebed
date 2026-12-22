const std = @import("std");

const java = @import("java");
const mc = @import("mc");
const oop = java.oop;
const Chunk = mc.Chunk;

const fixture = @import("fixture.zig");

test "the blank chunk answers as b1.7.3 does" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var world: mc.World = .{ .rand = .init(0) };
    var made: ?*Chunk = null;
    defer if (made) |c| c.deinit();
    var entity: mc.Entity = .{};
    var tile: mc.TileEntity = .init();
    var found: std.ArrayList(*mc.Entity) = .empty;
    defer found.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/EmptyChunk.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            if (made) |c| c.deinit();
            made = null;
            world.random_seed = r.arg(i64, 0);
            const x = r.arg(i32, 1);
            const z = r.arg(i32, 2);
            if (r.arg(bool, 3)) {
                const blocks = try gpa.alloc(i8, 32768);
                @memset(blocks, 0);
                made = &(try mc.EmptyChunk.initBlocks(gpa, &world, blocks, x, z)).base;
            } else {
                made = &(try mc.EmptyChunk.init(gpa, &world, x, z)).base;
            }
            try r.expect(bool, 0, made.?.never_save);
            continue;
        }
        const c = made.?;
        if (r.is("isAtLocation")) {
            try r.expect(bool, 0, oop.virtual(Chunk, "isAtLocation", c, .{ r.arg(i32, 0), r.arg(i32, 1) }));
        } else if (r.is("reads")) {
            const x = r.arg(i32, 0);
            const y = r.arg(i32, 1);
            const z = r.arg(i32, 2);
            try r.expect(i32, 0, oop.virtual(Chunk, "getHeightValue", c, .{ x, z }));
            try r.expect(i32, 1, oop.virtual(Chunk, "getBlockID", c, .{ x, y, z }));
            try r.expect(i32, 2, oop.virtual(Chunk, "getBlockMetadata", c, .{ x, y, z }));
            try r.expect(i32, 3, oop.virtual(Chunk, "getSavedLightValue", c, .{ .sky, x, y, z }));
            try r.expect(i32, 4, oop.virtual(Chunk, "getBlockLightValue", c, .{ x, y, z, 3 }));
            try r.expect(bool, 5, oop.virtual(Chunk, "canBlockSeeTheSky", c, .{ x, y, z }));
            try r.expect(bool, 6, oop.virtual(Chunk, "getChunkBlockTileEntity", c, .{ x, y, z }) == null);
            try r.expect(bool, 7, oop.virtual(Chunk, "isEmpty", c, .{}));
        } else if (r.is("writes")) {
            const x = r.arg(i32, 0);
            const y = r.arg(i32, 1);
            const z = r.arg(i32, 2);
            try r.expect(bool, 0, oop.virtual(Chunk, "setBlockIDWithMetadata", c, .{ x, y, z, 1, 2 }));
            try r.expect(bool, 1, oop.virtual(Chunk, "setBlockID", c, .{ x, y, z, 1 }));
            oop.virtual(Chunk, "setBlockMetadata", c, .{ x, y, z, 3 });
            oop.virtual(Chunk, "setLightValue", c, .{ .block, x, y, z, 9 });
            try oop.virtual(Chunk, "addEntity", c, .{&entity});
            oop.virtual(Chunk, "removeEntity", c, .{&entity});
            oop.virtual(Chunk, "removeEntityAtIndex", c, .{ &entity, y });
            try oop.virtual(Chunk, "addTileEntity", c, .{&tile});
            try oop.virtual(Chunk, "setChunkBlockTileEntity", c, .{ x, y, z, &tile });
            oop.virtual(Chunk, "removeChunkBlockTileEntity", c, .{ x, y, z });
            oop.virtual(Chunk, "func_1014_a", c, .{});
            oop.virtual(Chunk, "generateHeightMap", c, .{});
            oop.virtual(Chunk, "generateSkylightMap", c, .{});
            oop.virtual(Chunk, "func_4143_d", c, .{});
            try oop.virtual(Chunk, "onChunkLoad", c, .{});
            oop.virtual(Chunk, "onChunkUnload", c, .{});
            oop.virtual(Chunk, "setChunkModified", c, .{});
            const box: mc.AxisAlignedBB = .{ .min_x = 0, .min_y = 0, .min_z = 0, .max_x = 16, .max_y = 128, .max_z = 16 };
            try oop.virtual(Chunk, "getEntitiesWithinAABBForEntity", c, .{ gpa, null, &box, &found });
            try oop.virtual(Chunk, "getEntitiesOfTypeWithinAAAB", c, .{ mc.Entity, gpa, &box, &found });
            try r.expect(i32, 2, @intCast(found.items.len));
            try r.expect(bool, 3, c.is_modified);
            try r.expect(bool, 4, c.has_entities);
            try r.expect(bool, 5, c.is_chunk_loaded);
            try r.expect(i32, 6, @intCast(c.chunk_tile_entity_map.count()));
        } else if (r.is("needsSaving")) {
            c.has_entities = true;
            c.is_modified = true;
            try r.expect(bool, 0, oop.virtual(Chunk, "needsSaving", c, .{r.arg(bool, 0)}));
            c.has_entities = false;
            c.is_modified = false;
        } else if (r.is("setChunkData")) {
            try r.expect(i32, 0, oop.virtual(Chunk, "setChunkData", c, .{ &.{}, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5), 0 }));
        } else if (r.is("random")) {
            var random = oop.virtual(Chunk, "getRandomWithSeed", c, .{r.arg(i64, 0)});
            try r.expect(i64, 0, random.nextLong());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}

test "the blank chunk zero fills the server's packet data as b1.7.3 does" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var world: mc.World = .{ .rand = .init(0) };
    const empty = try mc.EmptyChunk.init(gpa, &world, 3, -4);
    defer empty.base.deinit();

    var it = fixture.iter(@embedFile("fixtures/EmptyChunk.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("getChunkData")) {
            var data: [4000]i8 = undefined;
            for (&data, 0..) |*b, i| b.* = @intCast(i % 7 + 1);
            const res = oop.virtual(Chunk, "getChunkData", &empty.base, .{ &data, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5), r.arg(i32, 6) });
            try r.expect(i32, 0, res);
            try r.expectHashBytes(1, std.mem.sliceAsBytes(&data));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
