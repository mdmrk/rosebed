const std = @import("std");

const ScaledResolution = @import("mc").ScaledResolution;
const GameSettings = @import("mc").GameSettings;

const fixture = @import("fixture.zig");

test "gui scale factor and the divided sizes match b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/ScaledResolution.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("scaled")) {
            var settings = GameSettings{ .gui_scale = r.arg(i32, 0) };
            var resolution: ScaledResolution = .init(&settings, r.arg(i32, 1), r.arg(i32, 2));
            try r.expect(i32, 0, resolution.scale_factor);
            try r.expect(f64, 1, resolution.field_25121_a);
            try r.expect(f64, 2, resolution.field_25120_b);
            try r.expect(i32, 3, resolution.getScaledWidth());
            try r.expect(i32, 4, resolution.getScaledHeight());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
