const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Manager = mc.PropertyManager;

const io = std.testing.io;

var buffers: [3][8192]i8 = undefined;

fn bytes(comptime slot: usize, token: []const u8) []const u8 {
    return std.mem.sliceAsBytes(fixture.parseArray(i8, token, &buffers[slot]));
}

fn expectFile(dir: std.Io.Dir, token: []const u8) !void {
    var raw: [8192]u8 = undefined;
    const text = try dir.readFile(io, "server.properties", &raw);
    // The second line is the date. A file that was only read is cut the same way as by the generator.
    const a = if (std.mem.findScalar(u8, text, '\n')) |i| i + 1 else 0;
    const b = if (std.mem.findScalarPos(u8, text, a, '\n')) |i| i + 1 else 0;
    var body: [8192]u8 = undefined;
    const got = try std.fmt.bufPrint(&body, "{s}{s}", .{ text[0..a], text[b..] });
    try std.testing.expectEqualStrings(bytes(2, token), got);
}

test "server.properties is read and written as b1.7.3 does" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var path_buf: [256]u8 = undefined;
    const path = try std.fmt.bufPrint(&path_buf, ".zig-cache/tmp/{s}/server.properties", .{tmp.sub_path});

    var manager: ?Manager = null;
    defer if (manager) |*m| m.deinit();

    var it = fixture.iter(@embedFile("fixtures/PropertyManager.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            if (manager) |*m| m.deinit();
            manager = null;
            if (r.arg(bool, 0)) {
                try tmp.dir.writeFile(io, .{ .sub_path = "server.properties", .data = bytes(0, r.args[1]) });
            } else {
                tmp.dir.deleteFile(io, "server.properties") catch {};
            }
            manager = try Manager.init(gpa, io, path);
            try expectFile(tmp.dir, r.rets[0]);
            continue;
        }
        const m = &manager.?;
        if (r.is("getStringProperty")) {
            const got = try m.getStringProperty(bytes(0, r.args[0]), bytes(1, r.args[1]));
            try std.testing.expectEqualStrings(bytes(2, r.rets[0]), got);
            try expectFile(tmp.dir, r.rets[1]);
        } else if (r.is("getIntProperty")) {
            try r.expect(i32, 0, try m.getIntProperty(bytes(0, r.args[0]), r.arg(i32, 1)));
            try expectFile(tmp.dir, r.rets[1]);
        } else if (r.is("getBooleanProperty")) {
            try r.expect(bool, 0, try m.getBooleanProperty(bytes(0, r.args[0]), r.arg(bool, 1)));
            try expectFile(tmp.dir, r.rets[1]);
        } else if (r.is("setProperty")) {
            try m.setProperty(bytes(0, r.args[0]), r.arg(bool, 1));
            try expectFile(tmp.dir, r.rets[0]);
        } else if (r.is("saveProperties")) {
            try m.saveProperties();
            try expectFile(tmp.dir, r.rets[0]);
        } else if (r.is("generateNewProperties")) {
            try m.generateNewProperties();
            try expectFile(tmp.dir, r.rets[0]);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
