const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const DataWatcher = mc.DataWatcher;
const Object = DataWatcher.Object;
const WatchableObject = mc.WatchableObject;

test "entity metadata is ordered, compared and serialised like b1.7.3 on the client" {
    try replay(@embedFile("fixtures/DataWatcher.tsv"));
}

test "the server reports the same metadata changes as b1.7.3" {
    try replay(@embedFile("fixtures/DataWatcher.server.tsv"));
}

fn replay(text: []const u8) !void {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var watcher: DataWatcher = .empty;
    defer watcher.deinit(gpa);
    var it = fixture.iter(text);
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            watcher.deinit(gpa);
            watcher = .empty;
        } else if (std.mem.startsWith(u8, r.method, "add")) {
            try watcher.addObject(gpa, r.arg(i32, 0), objectArg(r, r.method["add".len..]));
        } else if (std.mem.startsWith(u8, r.method, "update")) {
            try watcher.updateObject(gpa, r.arg(i32, 0), objectArg(r, r.method["update".len..]));
            if (r.n_rets > 0) try r.expect(bool, 0, watcher.hasObjectChanged());
        } else if (r.is("getByte")) {
            try r.expect(i32, 0, watcher.getWatchableObjectByte(r.arg(i32, 0)));
        } else if (r.is("getInt")) {
            try r.expect(i32, 0, watcher.getWatchableObjectInt(r.arg(i32, 0)));
        } else if (r.is("getString")) {
            try r.expect([]const u8, 0, watcher.getWatchableObjectString(r.arg(i32, 0)));
        } else if (r.is("write")) {
            var out: std.Io.Writer.Allocating = .init(gpa);
            defer out.deinit();
            try watcher.writeWatchableObjects(&out.writer);
            try expectBytes(r, 0, out.written());
        } else if (r.is("writeNull")) {
            var out: std.Io.Writer.Allocating = .init(gpa);
            defer out.deinit();
            try DataWatcher.writeObjectsInListToStream(null, &out.writer);
            try expectBytes(r, 0, out.written());
        } else if (r.is("changed")) {
            var list = try watcher.getChangedObjects(gpa);
            defer if (list) |*l| DataWatcher.deinitList(gpa, l);
            try r.expect(i32, 0, if (list) |l| @intCast(l.items.len) else -1);
            var out: std.Io.Writer.Allocating = .init(gpa);
            defer out.deinit();
            try DataWatcher.writeObjectsInListToStream(if (list) |l| l.items else null, &out.writer);
            try expectBytes(r, 1, out.written());
        } else if (r.is("read")) {
            const in = try bytesOf(gpa, r.args[0]);
            defer gpa.free(in);
            var reader: std.Io.Reader = .fixed(in);
            var list = try DataWatcher.readWatchableObjects(gpa, &reader);
            defer if (list) |*l| DataWatcher.deinitList(gpa, l);
            try r.expect(i32, 0, if (list) |l| @intCast(l.items.len) else -1);
            var types: [256]i32 = undefined;
            const expected_types = fixture.parseArray(i32, r.rets[1], &types);
            var kept: std.ArrayList(?WatchableObject) = .empty;
            defer kept.deinit(gpa);
            for (if (list) |l| l.items else &.{}, 0..) |maybe, i| {
                const object_type: i32 = if (maybe) |o| o.getObjectType() else -1;
                if (object_type != expected_types[i]) {
                    std.debug.print("parity mismatch at fixture line {d}: entry {d} type java={d} zig={d}\n", .{ r.line, i, expected_types[i], object_type });
                    return error.ParityMismatch;
                }
                if (maybe != null) try kept.append(gpa, maybe);
            }
            try std.testing.expectEqual(expected_types.len, if (list) |l| l.items.len else 0);
            var out: std.Io.Writer.Allocating = .init(gpa);
            defer out.deinit();
            try DataWatcher.writeObjectsInListToStream(kept.items, &out.writer);
            try expectBytes(r, 2, out.written());
        } else if (r.is("readError")) {
            const in = try bytesOf(gpa, r.args[0]);
            defer gpa.free(in);
            var reader: std.Io.Reader = .fixed(in);
            const result = DataWatcher.readWatchableObjects(gpa, &reader);
            const name: []const u8 = if (result) |list| blk: {
                if (list) |l| {
                    var owned = l;
                    DataWatcher.deinitList(gpa, &owned);
                }
                break :blk "none";
            } else |err| switch (err) {
                error.EndOfStream => "EOF",
                error.StringTooLong => "TooLong",
                error.NegativeLength => "Negative",
                else => return err,
            };
            try r.expect([]const u8, 0, name);
        } else if (r.is("apply")) {
            const in = try bytesOf(gpa, r.args[0]);
            defer gpa.free(in);
            var reader: std.Io.Reader = .fixed(in);
            var list = (try DataWatcher.readWatchableObjects(gpa, &reader)).?;
            defer DataWatcher.deinitList(gpa, &list);
            try watcher.updateWatchedObjectsFromList(gpa, list.items);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}

fn objectArg(r: *const fixture.Record, kind: []const u8) Object {
    if (std.mem.eql(u8, kind, "Byte")) return .{ .byte = @intCast(r.arg(i32, 1)) };
    if (std.mem.eql(u8, kind, "Short")) return .{ .short = @intCast(r.arg(i32, 1)) };
    if (std.mem.eql(u8, kind, "Int")) return .{ .int = r.arg(i32, 1) };
    if (std.mem.eql(u8, kind, "Float")) return .{ .float = r.arg(f32, 1) };
    if (std.mem.eql(u8, kind, "String")) return .{ .string = r.arg([]const u8, 1) };
    if (std.mem.eql(u8, kind, "ItemStack")) return .{ .item_stack = .init(r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3)) };
    if (std.mem.eql(u8, kind, "Coords")) return .{ .chunk_coordinates = .init(r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3)) };
    std.debug.panic("unknown data type {s}", .{kind});
}

fn bytesOf(gpa: std.mem.Allocator, tok: []const u8) ![]u8 {
    std.debug.assert(std.mem.startsWith(u8, tok, "ab:"));
    var bytes: std.ArrayList(u8) = .empty;
    errdefer bytes.deinit(gpa);
    var parts = std.mem.splitScalar(u8, tok[3..], ',');
    while (parts.next()) |part| {
        if (part.len == 0) break;
        try bytes.append(gpa, @bitCast(try std.fmt.parseInt(i8, part, 10)));
    }
    return bytes.toOwnedSlice(gpa);
}

fn expectBytes(r: *const fixture.Record, i: usize, actual: []const u8) !void {
    const gpa = std.testing.allocator;
    const expected = try bytesOf(gpa, r.rets[i]);
    defer gpa.free(expected);
    if (std.mem.eql(u8, expected, actual)) return;
    std.debug.print("parity mismatch at fixture line {d}: {s} result {d}:\n  java={any}\n  zig ={any}\n", .{ r.line, r.method, i, expected, actual });
    return error.ParityMismatch;
}
