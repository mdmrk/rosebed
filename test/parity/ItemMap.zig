const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

test "ItemMap parity" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/ItemMap.tsv"));
    while (it.next()) |rec| {
        try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
