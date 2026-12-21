const std = @import("std");

const java = @import("java");

const fixture = @import("fixture.zig");

fn name(buf: []u8, n: i32) []const u8 {
    for (0..8) |k| {
        const pair = if ((n >> @intCast(k)) & 1 == 0) "Aa" else "BB";
        @memcpy(buf[k * 2 ..][0..2], pair);
    }
    const tail = std.fmt.bufPrint(buf[16..], "{d}", .{n >> 8}) catch unreachable;
    return buf[0 .. 16 + tail.len];
}

fn replay(comptime K: type, comptime Context: type, arena: std.mem.Allocator, ops: []const i32, expected: []const i32) !void {
    const gpa = std.testing.allocator;
    var map: java.HashMap(K, i32, Context) = .empty;
    defer map.deinit(gpa);
    var k: usize = 0;
    while (k < ops.len) : (k += 2) {
        const v = ops[k + 1];
        const key: K = if (K == i32) v else name(try arena.alloc(u8, 32), v);
        switch (ops[k]) {
            0 => _ = try map.put(gpa, key, v),
            1 => _ = map.remove(gpa, key),
            2 => {
                var it = map.iterator();
                while (it.next()) |n| if (@rem(n.value, v) == 0) it.remove(gpa);
            },
            else => map.clear(gpa),
        }
    }
    try std.testing.expectEqual(expected.len, map.count());
    var it = map.iterator();
    for (expected) |v| {
        const n = it.next().?;
        try std.testing.expectEqual(v, n.value);
        try std.testing.expectEqual(v, map.get(n.key).?);
    }
    try std.testing.expect(it.next() == null);
}

test "HashMap iterates in JDK 8's order, treeified bins included" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var it = fixture.iter(@embedFile("fixtures/JavaHashMap.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        defer _ = arena.reset(.retain_capacity);
        const a = arena.allocator();
        const ops = fixture.parseArray(i32, rec.args[0], try a.alloc(i32, 1000));
        const expected = fixture.parseArray(i32, rec.rets[0], try a.alloc(i32, 1000));
        errdefer std.debug.print("fixture line {d}\n", .{rec.line});
        if (rec.is("Integer")) {
            try replay(i32, java.IntegerContext, a, ops, expected);
        } else if (rec.is("String")) {
            try replay([]const u8, java.StringContext, a, ops, expected);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
