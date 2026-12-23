const std = @import("std");

const java = @import("java");
const mc = @import("mc");
const oop = java.oop;
const Format = mc.SaveFormatOld;
const Comparator = mc.SaveFormatComparator;
const NBTTagCompound = mc.NBTTagCompound;

const fixture = @import("fixture.zig");

const io = std.testing.io;

var buffer: [65536]i8 = undefined;

fn bytesArg(token: []const u8) []const u8 {
    return std.mem.sliceAsBytes(fixture.parseArray(i8, token, &buffer));
}

fn lessThan(_: void, a: []const u8, b: []const u8) bool {
    return std.mem.lessThan(u8, a, b);
}

fn byName(_: void, a: *Comparator, b: *Comparator) bool {
    return std.mem.lessThan(u8, a.getFileName(), b.getFileName());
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

fn expectEntry(r: *const fixture.Record, c: *const Comparator) !void {
    try std.testing.expectEqualStrings(r.ret([]const u8, 0), c.getFileName());
    try std.testing.expectEqualStrings(r.ret([]const u8, 1), c.getDisplayName());
    try r.expect(i64, 2, c.func_22163_e());
    try r.expect(i64, 3, c.func_22159_c());
    try r.expect(bool, 4, c.func_22161_d());
}

const Progress = struct {
    seen: [256]i32 = undefined,
    len: usize = 0,

    pub fn resetProgressAndMessage(_: *Progress, _: []const u8) void {}
    pub fn displayLoadingString(_: *Progress, _: []const u8) void {}
    pub fn setLoadingProgress(self: *Progress, percent: i32) void {
        self.seen[self.len] = percent;
        self.len += 1;
    }
};

test "world folders are listed, renamed, deleted and converted as b1.7.3 does" {
    const gpa = std.testing.allocator;
    const cwd = std.Io.Dir.cwd();
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();

    var plain: ?Format = null;
    var region: ?mc.SaveConverterMcRegion = null;
    defer if (plain) |*f| f.deinit();
    defer if (region) |*f| f.deinit();
    defer mc.RegionFileCache.func_22192_a(io);
    var format: *Format = undefined;
    var comparators: [2]?*Comparator = .{ null, null };
    defer for (comparators) |c| if (c) |p| p.destroy(gpa);
    var last: usize = 0;
    var entries: []*Comparator = &.{};
    var next_entry: usize = 0;
    defer Format.freeSaveList(gpa, entries);
    var kinds: usize = 0;

    var buf: [512]u8 = undefined;
    var it = fixture.iter(@embedFile("fixtures/SaveFormatOld.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("comparator")) {
            last = @intCast(r.arg(i32, 0));
            if (comparators[last]) |p| p.destroy(gpa);
            comparators[last] = null;
            comparators[last] = try .init(gpa, r.arg([]const u8, 1), r.arg([]const u8, 2), r.arg(i64, 3), r.arg(i64, 4), r.arg(bool, 5));
        } else if (r.is("getters")) {
            try expectEntry(r, comparators[last].?);
        } else if (r.is("compare")) {
            try r.expect(i32, 0, comparators[0].?.func_22160_a(comparators[1].?));
            try r.expect(i32, 1, comparators[0].?.compareTo(comparators[1].?));
        } else if (r.is("new")) {
            var dir_buf: [128]u8 = undefined;
            const root = try std.fmt.bufPrint(&dir_buf, ".zig-cache/tmp/{s}/k{d}/saves", .{ tmp.sub_path, kinds });
            kinds += 1;
            if (r.arg(bool, 0)) {
                region = try .init(gpa, io, root);
                format = oop.cast(Format, &region.?);
            } else {
                plain = try .init(gpa, io, root);
                format = &plain.?;
            }
            try r.expect(bool, 0, Format.isDirectory(io, root));
            try std.testing.expectEqualStrings(r.ret([]const u8, 1), format.interface().getFormatName());
        } else if (r.is("saveList")) {
            Format.freeSaveList(gpa, entries);
            entries = &.{};
            next_entry = 0;
            entries = try format.interface().getSaveList(gpa);
            std.mem.sort(*Comparator, entries, {}, byName);
            try r.expect(i32, 0, @intCast(entries.len));
        } else if (r.is("entry")) {
            try expectEntry(r, entries[next_entry]);
            next_entry += 1;
        } else if (r.is("put") or r.is("mkdir")) {
            const path = try std.fmt.bufPrint(&buf, "{s}/{s}", .{ format.field_22180_a, r.arg([]const u8, 0) });
            if (r.is("mkdir")) {
                try cwd.createDirPath(io, path);
            } else {
                try cwd.createDirPath(io, std.fs.path.dirname(path).?);
                try cwd.writeFile(io, .{ .sub_path = path, .data = bytesArg(r.args[1]) });
            }
        } else if (r.is("info")) {
            var found = try format.interface().getWorldInfo(r.arg([]const u8, 0));
            defer if (found) |*w| w.deinit();
            try r.expect(bool, 0, found != null);
            if (found) |w| {
                try std.testing.expectEqualStrings(r.ret([]const u8, 1), w.getWorldName());
                try r.expect(i32, 2, w.getSaveVersion());
                try r.expect(i64, 3, w.getSizeOnDisk());
            }
        } else if (r.is("isOld")) {
            try r.expect(bool, 0, try format.interface().isOldMapFormat(r.arg([]const u8, 0)));
        } else if (r.is("rename")) {
            try format.interface().renameWorld(r.arg([]const u8, 0), r.arg([]const u8, 1));
        } else if (r.is("dump")) {
            const path = try std.fmt.bufPrint(&buf, "{s}/{s}", .{ format.field_22180_a, r.arg([]const u8, 0) });
            const tag: ?*NBTTagCompound = blk: {
                const data = cwd.readFileAlloc(io, path, gpa, .unlimited) catch break :blk null;
                defer gpa.free(data);
                var in: std.Io.Reader = .fixed(data);
                break :blk mc.CompressedStreamTools.func_1138_a(gpa, &in) catch null;
            };
            defer if (tag) |t| t.destroy();
            try r.expect(bool, 0, tag != null);
            if (tag) |t| {
                try (try t.getCompoundTag("Data")).setLong("LastPlayed", 0);
                var out: std.Io.Writer.Allocating = .init(gpa);
                defer out.deinit();
                try mc.NBTBase.writeTag(&t.base, &out.writer);
                try std.testing.expectEqualSlices(u8, bytesArg(r.rets[1]), out.written());
            }
        } else if (r.is("tree")) {
            try expectTree(gpa, r.ret([]const u8, 0), format.field_22180_a);
        } else if (r.is("flush")) {
            format.interface().flushCache();
        } else if (r.is("loader")) {
            _ = try format.interface().getSaveLoader(r.arg([]const u8, 0), true);
            const class: []const u8 = switch (format.handlers.items[format.handlers.items.len - 1]) {
                .plain => "SaveHandler",
                .manager => "PlayerNBTManager",
                .old_dir => "SaveOldDir",
            };
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), class);
        } else if (r.is("convert")) {
            var progress: Progress = .{};
            const result: []const u8 = if (format.interface().convertMapFormat(r.arg([]const u8, 0), .from(Progress, &progress))) |done|
                (if (done) "true" else "false")
            else |e| switch (e) {
                error.Overflow, error.InvalidCharacter => "number",
                error.NullPointerException => "null",
                else => return e,
            };
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), result);
            var expected: [256]i32 = undefined;
            try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[1], &expected), progress.seen[0..progress.len]);
        } else if (r.is("delete")) {
            const result: []const u8 = if (format.interface().deleteWorldDirectory(r.arg([]const u8, 0))) |_| "ok" else |e| switch (e) {
                error.NullPointerException => "null",
                else => return e,
            };
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), result);
        } else if (r.is("want")) {
            // The coordinates the chunk records ask about.
        } else if (r.is("chunk")) {
            const dir = try std.fs.path.join(gpa, &.{ format.field_22180_a, r.arg([]const u8, 0) });
            defer gpa.free(dir);
            const input = try mc.RegionFileCache.getChunkInputStream(gpa, io, dir, r.arg(i32, 1), r.arg(i32, 2));
            defer if (input) |in| in.destroy();
            try r.expect(bool, 0, input != null);
            if (input) |in| {
                const data = try in.reader().allocRemaining(gpa, .unlimited);
                defer gpa.free(data);
                try r.expectHashBytes(1, data);
            }
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}

test "the server's format hands out a player manager" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var buf: [128]u8 = undefined;
    const root = try std.fmt.bufPrint(&buf, ".zig-cache/tmp/{s}", .{tmp.sub_path});
    var format: Format = try .init(gpa, io, root);
    defer format.deinit();
    format.is_server = true;

    var it = fixture.iter(@embedFile("fixtures/SaveFormatOld.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("loader")) {
            _ = try format.interface().getSaveLoader(r.arg([]const u8, 0), r.arg(bool, 1));
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), "PlayerNBTManager");
            try std.testing.expect(format.handlers.items[format.handlers.items.len - 1] == .manager);
            const players = try std.fs.path.join(gpa, &.{ root, r.arg([]const u8, 0), "players" });
            defer gpa.free(players);
            try r.expect(bool, 1, Format.isDirectory(io, players));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
