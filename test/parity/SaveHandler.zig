const std = @import("std");

const java = @import("java");
const mc = @import("mc");
const oop = java.oop;
const SaveHandler = mc.SaveHandler;
const NBTTagCompound = mc.NBTTagCompound;

const fixture = @import("fixture.zig");

const io = std.testing.io;

var buffer: [8192]i8 = undefined;

fn bytesArg(token: []const u8) []const u8 {
    return std.mem.sliceAsBytes(fixture.parseArray(i8, token, &buffer));
}

fn readCompound(gpa: std.mem.Allocator, bytes: []const u8) !*NBTTagCompound {
    var reader: std.Io.Reader = .fixed(bytes);
    const tag = try mc.NBTBase.readTag(gpa, &reader);
    return oop.cast(NBTTagCompound, tag);
}

fn expectTag(gpa: std.mem.Allocator, expected: []const u8, tag: *NBTTagCompound) !void {
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try mc.NBTBase.writeTag(&tag.base, &out.writer);
    try std.testing.expectEqualSlices(u8, bytesArg(expected), out.written());
}

fn lessThan(_: void, a: []const u8, b: []const u8) bool {
    return std.mem.lessThan(u8, a, b);
}

fn list(arena: std.mem.Allocator, path: []const u8, prefix: []const u8, out: *std.ArrayList([]const u8)) !void {
    var dir = try std.Io.Dir.cwd().openDir(io, path, .{ .iterate = true });
    defer dir.close(io);
    var it = dir.iterate();
    while (try it.next(io)) |entry| {
        const is_dir = entry.kind == .directory;
        const name = try std.mem.concat(arena, u8, &.{ prefix, entry.name, if (is_dir) "/" else "" });
        try out.append(arena, name);
        if (is_dir) try list(arena, try std.fs.path.join(arena, &.{ path, entry.name }), name, out);
    }
}

fn expectTree(gpa: std.mem.Allocator, expected: []const u8, path: []const u8) !void {
    var heap: std.heap.ArenaAllocator = .init(gpa);
    defer heap.deinit();
    const arena = heap.allocator();
    var names: std.ArrayList([]const u8) = .empty;
    try list(arena, path, "", &names);
    std.mem.sort([]const u8, names.items, {}, lessThan);
    var joined: std.ArrayList(u8) = .empty;
    for (names.items) |name| {
        try joined.appendSlice(arena, name);
        try joined.append(arena, ';');
    }
    try std.testing.expectEqualStrings(expected, joined.items);
}

test "save folders are made, locked, read and written as b1.7.3 does" {
    const gpa = std.testing.allocator;
    const cwd = std.Io.Dir.cwd();
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var root_buf: [128]u8 = undefined;
    const root = try std.fmt.bufPrint(&root_buf, ".zig-cache/tmp/{s}", .{tmp.sub_path});

    // A SaveOldDir when the record says so, seen through the SaveHandler at its root.
    var plain: ?SaveHandler = null;
    var old: ?mc.SaveOldDir = null;
    defer if (plain) |*h| h.deinit();
    defer if (old) |*h| h.deinit();
    var handler: *SaveHandler = undefined;
    var info: ?mc.WorldInfo = null;
    defer if (info) |*w| w.deinit();

    var buf: [512]u8 = undefined;
    var it = fixture.iter(@embedFile("fixtures/SaveHandler.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            if (plain) |*h| h.deinit();
            plain = null;
            if (old) |*h| h.deinit();
            old = null;
            if (r.arg(bool, 0)) {
                old = try .init(gpa, io, root, r.arg([]const u8, 1), r.arg(bool, 2));
                handler = oop.cast(SaveHandler, &old.?);
            } else {
                plain = try .init(gpa, io, root, r.arg([]const u8, 1), r.arg(bool, 2));
                handler = &plain.?;
            }
        } else if (r.is("tree")) {
            try expectTree(gpa, r.ret([]const u8, 0), handler.getSaveDirectory());
        } else if (r.is("lockLength")) {
            const path = try std.fmt.bufPrint(&buf, "{s}/session.lock", .{handler.save_directory});
            try r.expect(i64, 0, @intCast((try cwd.statFile(io, path, .{})).size));
        } else if (r.is("lock")) {
            const path = try std.fmt.bufPrint(&buf, "{s}/session.lock", .{handler.save_directory});
            SaveHandler.delete(io, path);
            const mode = r.arg(i32, 0);
            var bytes: [12]u8 = @splat(0);
            std.mem.writeInt(i64, bytes[0..8], if (mode == 3) handler.now + 1 else handler.now, .big);
            bytes[11] = 5;
            switch (mode) {
                1 => {},
                2 => try cwd.writeFile(io, .{ .sub_path = path, .data = &@as([7]u8, @splat(0)) }),
                5 => try cwd.createDir(io, path, .default_dir),
                else => try cwd.writeFile(io, .{ .sub_path = path, .data = bytes[0..if (mode == 4) 12 else 8] }),
            }
            const result: []const u8 = if (oop.virtual(SaveHandler, "checkSessionLock", handler, .{})) |_| "ok" else |e| switch (e) {
                error.SaveAccessedElsewhere => "elsewhere",
                error.SessionLockFailed => "failed",
                else => return e,
            };
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), result);
            if (mode == 5) SaveHandler.delete(io, path);
        } else if (r.is("mapFile")) {
            const path = try oop.virtual(SaveHandler, "getMapFileFromName", handler, .{ gpa, r.arg([]const u8, 0) });
            defer gpa.free(path);
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), path[handler.save_directory.len..]);
        } else if (r.is("getChunkLoader")) {
            var provider: mc.WorldProvider = .{ .kind = if (r.arg(bool, 0)) .hell else .surface };
            _ = try oop.virtual(SaveHandler, "getChunkLoader", handler, .{&provider});
            const made = handler.loaders.items[handler.loaders.items.len - 1];
            const class: []const u8, const dir: []const u8 = switch (made.ptr) {
                .chunk => |l| .{ "ChunkLoader", l.save_dir },
                .region => |l| .{ "McRegionChunkLoader", l.world_dir },
            };
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), class);
            try std.testing.expectEqualStrings(r.ret([]const u8, 1), dir[handler.save_directory.len..]);
        } else if (r.is("put") or r.is("mkdir") or r.is("rm")) {
            const path = try std.fmt.bufPrint(&buf, "{s}/{s}", .{ handler.save_directory, r.arg([]const u8, 0) });
            cwd.deleteTree(io, path) catch {};
            if (r.is("mkdir")) try cwd.createDirPath(io, path);
            if (r.is("put")) try cwd.writeFile(io, .{ .sub_path = path, .data = bytesArg(r.args[1]) });
        } else if (r.is("dump")) {
            const path = try std.fmt.bufPrint(&buf, "{s}/{s}", .{ handler.save_directory, r.arg([]const u8, 0) });
            const is_file = if (cwd.statFile(io, path, .{})) |s| s.kind == .file else |_| false;
            try r.expect(bool, 0, is_file);
            if (is_file) {
                const data = try cwd.readFileAlloc(io, path, gpa, .unlimited);
                defer gpa.free(data);
                var in: std.Io.Reader = .fixed(data);
                const tag = try mc.CompressedStreamTools.func_1138_a(gpa, &in);
                defer tag.destroy();
                try (try tag.getCompoundTag("Data")).setLong("LastPlayed", 0);
                try expectTag(gpa, r.rets[1], tag);
            }
        } else if (r.is("load")) {
            var loaded = try oop.virtual(SaveHandler, "loadWorldInfo", handler, .{});
            defer if (loaded) |*w| w.deinit();
            try r.expect(bool, 0, loaded != null);
            if (loaded) |w| {
                try r.expect(i64, 1, w.getRandomSeed());
                try r.expect(i32, 2, w.getSpawnX());
                try r.expect(i64, 3, w.getWorldTime());
                try r.expect(i32, 4, w.getDimension());
                try std.testing.expectEqualStrings(r.ret([]const u8, 5), w.getWorldName());
                try r.expect(bool, 6, w.getPlayerNBTTagCompound() != null);
            }
        } else if (r.is("save")) {
            const tag = try readCompound(gpa, bytesArg(r.args[1]));
            defer tag.destroy();
            const next: mc.WorldInfo = try .init(gpa, tag);
            if (info) |*w| w.deinit();
            info = next;
            if (r.arg(bool, 0)) {
                try oop.virtual(SaveHandler, "saveWorldInfoAndPlayer", handler, .{ &info.?, &.{} });
            } else {
                try oop.virtual(SaveHandler, "saveWorldInfo", handler, .{&info.?});
            }
        } else if (r.is("version")) {
            try r.expect(i32, 0, info.?.getSaveVersion());
        } else if (r.is("mp")) {
            var mp: mc.SaveHandlerMP = .init();
            const interface: mc.ISaveHandler = .from(mc.SaveHandlerMP, &mp);
            try interface.checkSessionLock();
            var none: mc.WorldInfo = try .initSeed(gpa, 0, "");
            defer none.deinit();
            try interface.saveWorldInfo(&none);
            try interface.saveWorldInfoAndPlayer(&none, &.{});
            var provider: mc.WorldProvider = .{};
            try r.expect(bool, 0, (try interface.loadWorldInfo()) == null);
            try r.expect(bool, 1, (try interface.getChunkLoader(&provider)) == null);
            try r.expect(bool, 2, (try interface.getMapFileFromName(gpa, "a")) == null);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
