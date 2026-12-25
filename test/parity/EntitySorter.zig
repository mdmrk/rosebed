const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

fn renderer(r: *const fixture.Record, i: usize) mc.Minecraft.WorldRenderer {
    var buf: [3]i32 = undefined;
    const c = fixture.parseArray(i32, r.args[i], &buf);
    return .{ .pos_x_plus = c[0], .pos_y_plus = c[1], .pos_z_plus = c[2] };
}

test "chunk renderers sort by distance as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/EntitySorter.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("sort")) {
            var entity: mc.Entity = .{ .pos_x = r.arg(f64, 0), .pos_y = r.arg(f64, 1), .pos_z = r.arg(f64, 2) };
            const sorter: mc.EntitySorter = .init(&entity);
            const a = renderer(r, 3);
            const b = renderer(r, 4);
            try r.expect(i32, 0, sorter.sortByDistanceToEntity(&a, &b));
            try r.expect(i32, 1, sorter.compare(&a, &b));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
