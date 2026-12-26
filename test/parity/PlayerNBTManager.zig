const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const io = std.testing.io;

var buffer: [1024]i8 = undefined;

fn bytesArg(token: []const u8) []const u8 {
    return std.mem.sliceAsBytes(fixture.parseArray(i8, token, &buffer));
}

test "the server's player files are read as b1.7.3 does" {
    const gpa = std.testing.allocator;
    const cwd = std.Io.Dir.cwd();
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var root_buf: [128]u8 = undefined;
    const root = try std.fmt.bufPrint(&root_buf, ".zig-cache/tmp/{s}", .{tmp.sub_path});

    var manager: ?mc.PlayerNBTManager = null;
    defer if (manager) |*m| m.deinit();

    var buf: [256]u8 = undefined;
    var it = fixture.iter(@embedFile("fixtures/PlayerNBTManager.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            manager = try .init(gpa, io, root, r.arg([]const u8, 0), true);
            const made = if (cwd.statFile(io, manager.?.base.players_directory, .{})) |s| s.kind == .directory else |_| false;
            try r.expect(bool, 0, made);
            const interface: mc.ISaveHandler = .from(mc.PlayerNBTManager, &manager.?);
            try r.expect(bool, 1, interface.getPlayerFileData().?.ptr == @as(*anyopaque, &manager.?));
            interface.flush();
        } else if (r.is("put")) {
            const path = try std.fmt.bufPrint(&buf, "{s}/{s}.dat", .{ manager.?.base.players_directory, r.arg([]const u8, 0) });
            try cwd.writeFile(io, .{ .sub_path = path, .data = bytesArg(r.args[1]) });
        } else if (r.is("getPlayerData")) {
            const tag = try manager.?.getPlayerData(r.arg([]const u8, 0));
            defer if (tag) |t| t.destroy();
            try r.expect(bool, 0, tag != null);
            if (tag) |t| {
                var out: std.Io.Writer.Allocating = .init(gpa);
                defer out.deinit();
                try mc.NBTBase.writeTag(&t.base, &out.writer);
                try std.testing.expectEqualSlices(u8, bytesArg(r.rets[1]), out.written());
            }
        } else if (r.is("loader")) {
            const m = &manager.?;
            var provider: mc.WorldProvider = .{ .kind = if (r.arg(bool, 0)) .hell else .surface };
            _ = try m.getChunkLoader(&provider);
            const made = m.base.loaders.items[m.base.loaders.items.len - 1];
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), if (made.ptr == .chunk) "ChunkLoader" else "McRegionChunkLoader");
            try std.testing.expectEqualStrings(r.ret([]const u8, 1), made.ptr.chunk.save_dir[m.base.save_directory.len..]);
            try r.expect(bool, 2, isFolder(try inWorld(&buf, m, "DIM-1")));
        } else if (r.is("folder")) {
            var inner: [64]u8 = undefined;
            const name = try std.fmt.bufPrint(&inner, "{s}/x", .{r.arg([]const u8, 0)});
            try cwd.createDirPath(io, try inWorld(&buf, &manager.?, name));
        } else if (r.is("clear")) {
            for ([_][]const u8{ "level.dat_new", "level.dat_old" }) |name| try cwd.deleteTree(io, try inWorld(&buf, &manager.?, name));
        } else if (r.is("clearLast")) {
            try cwd.deleteTree(io, try inWorld(&buf, &manager.?, "level.dat"));
        } else if (r.is("save")) {
            const m = &manager.?;
            const tag: *mc.NBTTagCompound = try .init(gpa);
            defer tag.destroy();
            try tag.setLong("RandomSeed", r.arg(i64, 0));
            var info: mc.WorldInfo = try .init(gpa, tag);
            defer info.deinit();
            try m.saveWorldInfo(&info);
            for ([_][]const u8{ "level.dat", "level.dat_old", "level.dat_new" }, 0..) |name, i| {
                var said: [32]u8 = undefined;
                try std.testing.expectEqualStrings(r.ret([]const u8, i), try look(&said, try inWorld(&buf, m, name)));
            }
        } else if (r.is("full")) {
            try cwd.createDirPath(io, try std.fmt.bufPrint(&buf, "{s}/full", .{root}));
            try cwd.symLink(io, "/dev/full", try std.fmt.bufPrint(&buf, "{s}/full/session.lock", .{root}), .{});
            try std.testing.expectEqualStrings("Failed to check session lock, aborting", r.ret([]const u8, 0));
            try std.testing.expectError(error.SessionLockNotWritten, mc.PlayerNBTManager.init(gpa, io, root, "full", false));
            try r.expect(bool, 1, isFolder(try std.fmt.bufPrint(&buf, "{s}/full/players", .{root})));
            try r.expect(bool, 2, isFolder(try std.fmt.bufPrint(&buf, "{s}/full/data", .{root})));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}

fn inWorld(buf: []u8, manager: *const mc.PlayerNBTManager, name: []const u8) ![]const u8 {
    return std.fmt.bufPrint(buf, "{s}/{s}", .{ manager.base.save_directory, name });
}

fn isFolder(path: []const u8) bool {
    const found = std.Io.Dir.cwd().statFile(io, path, .{}) catch return false;
    return found.kind == .directory;
}

/// What is there: nothing, a folder, or a file and the seed it has.
fn look(buf: []u8, path: []const u8) ![]const u8 {
    std.Io.Dir.cwd().access(io, path, .{}) catch return "none";
    if (isFolder(path)) return "folder";
    var info = try mc.SaveHandler.readWorldInfo(std.testing.allocator, io, path);
    defer info.deinit();
    return std.fmt.bufPrint(buf, "seed {d}", .{info.getRandomSeed()});
}
