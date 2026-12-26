const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const MCHash = mc.MCHash;
const MCHashEntry = mc.MCHashEntry;
const PathPoint = mc.PathPoint;
const PlayerHash = mc.PlayerHash;
const PlayerHashEntry = mc.PlayerHashEntry;

// Values are small non-zero integers disguised as pointers; 0 stands for Java's null.
fn val(v: i32) ?*anyopaque {
    return if (v == 0) null else @ptrFromInt(@as(usize, @intCast(v)));
}

fn unval(p: ?*anyopaque) i32 {
    return if (p) |ptr| @intCast(@intFromPtr(ptr)) else 0;
}

test "the client's int hash table grows, collides and removes like b1.7.3" {
    try replayMC(@embedFile("fixtures/MCHash.tsv"));
}

test "the server's int hash table also answers containsItem like b1.7.3" {
    try replayMC(@embedFile("fixtures/MCHash.server.tsv"));
}

fn replayMC(text: []const u8) !void {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var h: MCHash = try .init(gpa);
    defer h.deinit(gpa);
    var it = fixture.iter(text);
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("addKey")) {
            try h.addKey(gpa, r.arg(i32, 0), val(r.arg(i32, 1)));
        } else if (r.is("lookup")) {
            try r.expect(i32, 0, unval(h.lookup(r.arg(i32, 0))));
        } else if (r.is("containsItem")) {
            try r.expect(bool, 0, h.containsItem(r.arg(i32, 0)));
        } else if (r.is("removeObject")) {
            const key = r.arg(i32, 0);
            const entry = h.removeEntry(key);
            try r.expect(i32, 0, if (entry) |e| unval(e.value_entry) else 0);
            if (entry) |e| gpa.destroy(e);
        } else if (r.is("clearMap")) {
            h.clearMap(gpa);
        } else if (r.is("getHash")) {
            try r.expect(i32, 0, MCHash.getHash(r.arg(i32, 0)));
        } else if (r.is("MCHashEntry")) {
            try checkEntries(MCHashEntry, i32, r);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}

test "the server's player hash table keys on longs like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var h: PlayerHash = try .init(gpa);
    defer h.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/PlayerHash.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("add")) {
            try h.add(gpa, r.arg(i64, 0), val(r.arg(i32, 1)));
        } else if (r.is("getValueByKey")) {
            try r.expect(i32, 0, unval(h.getValueByKey(r.arg(i64, 0))));
        } else if (r.is("remove")) {
            const entry = h.removeKey(r.arg(i64, 0));
            try r.expect(i32, 0, if (entry) |e| unval(e.value) else 0);
            if (entry) |e| gpa.destroy(e);
        } else if (r.is("getHashCode")) {
            try r.expect(i32, 0, PlayerHash.getHashCode(r.arg(i64, 0)));
        } else if (r.is("PlayerHashEntry")) {
            try checkEntries(PlayerHashEntry, i64, r);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}

fn point(kind: i32) ?PathPoint {
    return switch (kind) {
        0 => null,
        1 => .init(1, 2, 3),
        2 => .init(-4, 2, 3),
        3 => .init(1, 2, -3),
        4 => .init(1, 258, 3),
        else => unreachable,
    };
}

// Two entries on their own. The second value is -1 when it is the very object of the first.
fn checkEntries(comptime Entry: type, comptime Key: type, r: *const fixture.Record) !void {
    const gpa = std.testing.allocator;
    const same = r.arg(i32, 3) == -1;
    var point_a = point(r.arg(i32, 1));
    var point_b = if (same) null else point(r.arg(i32, 3));
    const value_a: Entry.Value = if (point_a) |*p| p else null;
    const value_b: Entry.Value = if (same) value_a else if (point_b) |*p| p else null;
    var a: Entry = .init(7, r.arg(Key, 0), value_a, null);
    const b: Entry = .init(9, r.arg(Key, 2), value_b, &a);

    try r.expect(Key, 0, if (Entry == MCHashEntry) a.getHash() else a.getKey());
    try r.expect(bool, 1, a.getValue() == value_a);
    try r.expect(i32, 2, a.hashCode());
    const text = try a.toString(PathPoint, gpa);
    defer gpa.free(text);
    try r.expect([]const u8, 3, text);
    try r.expect(bool, 4, a.equals(PathPoint, &b));
    try r.expect(bool, 5, b.equals(PathPoint, &a));
    try r.expect(bool, 6, a.equals(PathPoint, &a));
    // Java's null, and an object of another class.
    try r.expect(bool, 7, a.equals(PathPoint, null));
    try r.expect(bool, 8, a.equals(PathPoint, null));
}
