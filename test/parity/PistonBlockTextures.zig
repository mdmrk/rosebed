const std = @import("std");

const PistonBlockTextures = @import("mc").PistonBlockTextures;

const fixture = @import("fixture.zig");

test "the piston texture tables hold the same numbers as b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/PistonBlockTextures.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("init")) {
            _ = PistonBlockTextures.init();
        } else if (r.is("field_31057_a")) {
            inline for (PistonBlockTextures.field_31057_a, 0..) |v, i| try r.expect(i32, i, v);
        } else if (r.is("field_31056_b")) {
            inline for (PistonBlockTextures.field_31056_b, 0..) |v, i| try r.expect(i32, i, v);
        } else if (r.is("field_31059_c")) {
            inline for (PistonBlockTextures.field_31059_c, 0..) |v, i| try r.expect(i32, i, v);
        } else if (r.is("field_31058_d")) {
            inline for (PistonBlockTextures.field_31058_d, 0..) |v, i| try r.expect(i32, i, v);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
