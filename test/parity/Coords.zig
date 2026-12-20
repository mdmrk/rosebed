const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const ChunkCoordinates = mc.ChunkCoordinates;
const ChunkCoordIntPair = mc.ChunkCoordIntPair;
const ChunkPosition = mc.ChunkPosition;

test "chunk and block coordinates hash, compare and measure like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/Coords.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("ChunkCoordIntPair.chunkXZ2Int")) {
            try r.expect(i32, 0, ChunkCoordIntPair.chunkXZ2Int(r.arg(i32, 0), r.arg(i32, 1)));
        } else if (r.is("ChunkCoordIntPair.hashCode")) {
            try r.expect(i32, 0, ChunkCoordIntPair.init(r.arg(i32, 0), r.arg(i32, 1)).hashCode());
        } else if (r.is("ChunkCoordinates.hashCode")) {
            try r.expect(i32, 0, ChunkCoordinates.init(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2)).hashCode());
        } else if (r.is("ChunkCoordinates.compareTo")) {
            const p = ChunkCoordinates.init(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
            try r.expect(i32, 0, p.compareTo(.init(r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5))));
        } else if (r.is("ChunkCoordinates.equals")) {
            const p = ChunkCoordinates.init(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
            try r.expect(bool, 0, p.equals(.init(r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5))));
        } else if (r.is("ChunkCoordinates.getSqDistanceTo")) {
            const p = ChunkCoordinates.init(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
            try r.expect(f64, 0, p.getSqDistanceTo(r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5)));
        } else if (r.is("ChunkPosition.hashCode")) {
            try r.expect(i32, 0, ChunkPosition.init(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2)).hashCode());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
