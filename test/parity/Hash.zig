const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const MCHash = mc.MCHash;
const PlayerHash = mc.PlayerHash;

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
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
