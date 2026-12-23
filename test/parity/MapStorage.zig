const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const MapData = mc.MapData;
const MapStorage = mc.MapStorage;

const Directory = struct {
    path: []const u8,

    fn mapFile(ptr: *anyopaque, gpa: std.mem.Allocator, name: []const u8) anyerror!?[]u8 {
        const self: *Directory = @ptrCast(@alignCast(ptr));
        return try std.fmt.allocPrint(gpa, "{s}/{s}.dat", .{ self.path, name });
    }
};

test "maps and id counts are stored as b1.7.3 stores them" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var path_buf: [128]u8 = undefined;
    var dir: Directory = .{ .path = try std.fmt.bufPrint(&path_buf, ".zig-cache/tmp/{s}", .{tmp.sub_path}) };
    var vtable: mc.ISaveHandler.VTable = undefined;
    vtable.getMapFileFromName = Directory.mapFile;
    const handler: mc.ISaveHandler = .{ .ptr = &dir, .vtable = &vtable };

    var storage: MapStorage = .init(gpa, io, null);
    defer storage.deinit();

    var it = fixture.iter(@embedFile("fixtures/MapStorage.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        var name_buf: [32]u8 = undefined;
        if (r.is("open")) {
            storage.deinit();
            storage = .init(gpa, io, if (r.arg(bool, 0)) handler else null);
        } else if (r.is("id")) {
            try r.expect(i32, 0, try storage.getUniqueDataId(r.arg([]const u8, 0)));
            if (storage.save_handler != null) {
                const bytes = try tmp.dir.readFileAlloc(io, "idcounts.dat", gpa, .unlimited);
                defer gpa.free(bytes);
                try r.expectHashBytes(1, bytes);
            }
        } else if (r.is("set")) {
            const k = r.arg(i32, 0);
            const name = try std.fmt.bufPrint(&name_buf, "map_{d}", .{k});
            const m = try MapData.init(gpa, name);
            m.center_x = k * 100 - 100;
            m.scale = @intCast(k);
            m.colors[@intCast(k)] = @intCast(k + 1);
            if (k != 2) m.base.markDirty();
            try storage.setData(name, &m.base);
        } else if (r.is("saved")) {
            storage.saveAllData();
            const file = try std.fmt.bufPrint(&name_buf, "map_{d}.dat", .{r.arg(i32, 0)});
            const bytes: ?[]u8 = tmp.dir.readFileAlloc(io, file, gpa, .unlimited) catch null;
            defer if (bytes) |b| gpa.free(b);
            try r.expect(bool, 0, bytes != null);
            if (bytes) |b| {
                var reader: std.Io.Reader = .fixed(b);
                const root = try mc.CompressedStreamTools.func_1138_a(gpa, &reader);
                defer root.base.deinit();
                var out: std.Io.Writer.Allocating = .init(gpa);
                defer out.deinit();
                try mc.CompressedStreamTools.func_1139_a(root, &out.writer);
                try r.expectHashBytes(1, out.written());
            }
        } else if (r.is("garbage")) {
            try tmp.dir.writeFile(io, .{ .sub_path = "map_9.dat", .data = &.{ 1, 2, 3 } });
        } else if (r.is("load")) {
            const found = try storage.loadData(MapData, r.arg([]const u8, 0));
            try r.expect(i32, 0, if (found != null) 1 else 0);
            if (found != null) {
                const m: *MapData = @alignCast(@fieldParentPtr("base", found.?));
                try r.expect(i32, 1, m.center_x);
                try r.expect(i32, 2, m.scale);
                try r.expectHashBytes(3, std.mem.sliceAsBytes(m.colors));
            }
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
