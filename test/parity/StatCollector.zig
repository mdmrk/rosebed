const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const StatCollector = mc.StatCollector;

test "stat collector translations match b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/StatCollector.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("translateToLocal")) {
            try r.expect([]const u8, 0, StatCollector.translateToLocal(r.arg([]const u8, 0)));
        } else if (r.is("translateToLocalFormatted")) {
            var args: [4]java.Format.Arg = undefined;
            const n = r.n_args - 1;
            for (0..n) |k| args[k] = .{ .string = r.arg([]const u8, k + 1) };
            const s = try StatCollector.translateToLocalFormatted(gpa, r.arg([]const u8, 0), args[0..n]);
            defer gpa.free(s);
            try r.expect([]const u8, 0, s);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
