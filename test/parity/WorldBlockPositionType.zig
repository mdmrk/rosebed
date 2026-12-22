const std = @import("std");

const Position = @import("mc").WorldBlockPositionType;

const fixture = @import("fixture.zig");

test "the block position of b1.7.3 keeps its arguments and a countdown of 80" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/WorldBlockPositionType.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("init")) {
            const p: Position = .init(null, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4));
            const got = [_]i32{ p.field_1202_a, p.field_1201_b, p.field_1207_c, p.field_1206_d, p.field_1205_e, p.field_1204_f };
            var expected: [6]i32 = undefined;
            try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &expected), &got);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
