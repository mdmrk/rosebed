const std = @import("std");

const MathHelper = @import("mc").MathHelper;

const fixture = @import("fixture.zig");

test "MathHelper matches b1.7.3 on every static method" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/MathHelper.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("sin")) {
            try r.expect(f32, 0, MathHelper.sin(r.arg(f32, 0)));
        } else if (r.is("cos")) {
            try r.expect(f32, 0, MathHelper.cos(r.arg(f32, 0)));
        } else if (r.is("sqrt_float")) {
            try r.expect(f32, 0, MathHelper.sqrtFloat(r.arg(f32, 0)));
        } else if (r.is("sqrt_double")) {
            try r.expect(f32, 0, MathHelper.sqrtDouble(r.arg(f64, 0)));
        } else if (r.is("floor_float")) {
            try r.expect(i32, 0, MathHelper.floorFloat(r.arg(f32, 0)));
        } else if (r.is("floor_double")) {
            try r.expect(i32, 0, MathHelper.floorDouble(r.arg(f64, 0)));
        } else if (r.is("abs")) {
            try r.expect(f32, 0, MathHelper.abs(r.arg(f32, 0)));
        } else if (r.is("abs_max")) {
            try r.expect(f64, 0, MathHelper.absMax(r.arg(f64, 0), r.arg(f64, 1)));
        } else if (r.is("bucketInt")) {
            try r.expect(i32, 0, MathHelper.bucketInt(r.arg(i32, 0), r.arg(i32, 1)));
        } else if (r.is("stringNullOrLengthZero")) {
            try r.expect(bool, 0, MathHelper.stringNullOrLengthZero(r.arg([]const u8, 0)));
        } else if (r.is("stringNullOrLengthZeroNull")) {
            try r.expect(bool, 0, MathHelper.stringNullOrLengthZero(null));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
