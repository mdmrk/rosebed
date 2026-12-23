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
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
