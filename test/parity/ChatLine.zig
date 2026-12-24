const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

test "a chat line starts as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/ChatLine.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            const line = mc.ChatLine.init(r.args[0]["s:".len..]);
            try std.testing.expectEqualStrings(r.rets[0]["s:".len..], line.message);
            try r.expect(i32, 1, line.update_counter);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
