const std = @import("std");

const RedstoneUpdateInfo = @import("mc").RedstoneUpdateInfo;

const fixture = @import("fixture.zig");

test "a redstone update info keeps the four constructor arguments untouched" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/RedstoneUpdateInfo.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("init")) {
            const info: RedstoneUpdateInfo = RedstoneUpdateInfo.init(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i64, 3));
            try r.expect(i32, 0, info.x);
            try r.expect(i32, 1, info.y);
            try r.expect(i32, 2, info.z);
            try r.expect(i64, 3, info.update_time);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
