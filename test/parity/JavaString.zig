const std = @import("std");

const S = @import("java").string;

const fixture = @import("fixture.zig");

fn unescape(buf: []u8, s: []const u8) []const u8 {
    var n: usize = 0;
    var i: usize = 0;
    while (i < s.len) : (i += 1) {
        if (s[i] == '\\' and i + 1 < s.len) {
            i += 1;
            buf[n] = switch (s[i]) {
                't' => '\t',
                'n' => '\n',
                else => s[i],
            };
        } else buf[n] = s[i];
        n += 1;
    }
    return buf[0..n];
}

test "String.hashCode and length match the JVM" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/JavaString.tsv"));
    var buf: [4096]u8 = undefined;
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const s = unescape(&buf, rec.arg([]const u8, 0));
        if (rec.is("hashCode")) try rec.expect(i32, 0, S.hashCode(s)) else if (rec.is("length")) try rec.expect(i32, 0, S.length(s)) else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
