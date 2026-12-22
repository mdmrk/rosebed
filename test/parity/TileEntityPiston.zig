const std = @import("std");

const TileEntityPiston = @import("mc").TileEntityPiston;

const fixture = @import("fixture.zig");

test "piston accessors and interpolation match b1.7.3 bit for bit" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var tp: TileEntityPiston = undefined;
    var it = fixture.iter(@embedFile("fixtures/TileEntityPiston.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("piston")) {
            tp = TileEntityPiston.initExtended(
                r.arg(i32, 0),
                r.arg(i32, 1),
                r.arg(i32, 2),
                r.arg(bool, 3),
                r.arg(bool, 4),
            );
        } else if (r.is("getStoredBlockID")) {
            try r.expect(i32, 0, tp.getStoredBlockID());
        } else if (r.is("getBlockMetadata")) {
            try r.expect(i32, 0, tp.getBlockMetadata());
        } else if (r.is("func_31015_b")) {
            try r.expect(bool, 0, tp.func_31015_b());
        } else if (r.is("func_31009_d")) {
            try r.expect(i32, 0, tp.func_31009_d());
        } else if (r.is("func_31012_k")) {
            try r.expect(bool, 0, tp.func_31012_k());
        } else if (r.is("func_31008_a")) {
            try r.expect(f32, 0, tp.func_31008_a(r.arg(f32, 0)));
        } else if (r.is("func_31017_b")) {
            try r.expect(f32, 0, tp.func_31017_b(r.arg(f32, 0)));
        } else if (r.is("func_31014_c")) {
            try r.expect(f32, 0, tp.func_31014_c(r.arg(f32, 0)));
        } else if (r.is("func_31013_d")) {
            try r.expect(f32, 0, tp.func_31013_d(r.arg(f32, 0)));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
