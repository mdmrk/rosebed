const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Chunk = mc.Chunk;

fn check(r: *const fixture.Record, chunk: *Chunk) !void {
    try r.expect(bool, 0, oop.virtual(Chunk, "isEmpty", chunk, .{}));
    try r.expect(i32, 1, chunk.x_position);
    try r.expect(i32, 2, chunk.z_position);
    try r.expect(bool, 3, chunk.is_chunk_loaded);
    try r.expectHashBytes(4, @ptrCast(chunk.skylight_map.data));
    try r.expectHashBytes(5, @ptrCast(chunk.blocks));
}

test "the multiplayer chunk cache answers as b1.7.3 does" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var world: mc.World = .{ .rand = .init(0) };
    defer world.unloaded_entity_list.deinit(world.gpa);
    var provider = try mc.ChunkProviderClient.init(gpa, &world);
    defer provider.deinit();
    const iface = provider.iface();

    var it = fixture.iter(@embedFile("fixtures/ChunkProviderClient.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("prepareChunk")) {
            try check(r, try iface.prepareChunk(gpa, r.arg(i32, 0), r.arg(i32, 1)));
        } else if (r.is("provideChunk")) {
            try check(r, try iface.provideChunk(gpa, r.arg(i32, 0), r.arg(i32, 1)));
        } else if (r.is("func_539_c")) {
            try provider.func_539_c(r.arg(i32, 0), r.arg(i32, 1));
        } else if (r.is("chunkExists")) {
            try r.expect(bool, 0, iface.chunkExists(r.arg(i32, 0), r.arg(i32, 1)));
        } else if (r.is("makeString")) {
            try std.testing.expectEqualStrings(r.rets[0]["s:".len..], iface.makeString());
        } else if (r.is("populate")) {
            try iface.populate(iface, 0, 0);
        } else if (r.is("saveChunks")) {
            try r.expect(bool, 0, try iface.saveChunks(true, null));
        } else if (r.is("unload100OldestChunks")) {
            try r.expect(bool, 0, try iface.unload100OldestChunks());
        } else if (r.is("canSave")) {
            try r.expect(bool, 0, iface.canSave());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
