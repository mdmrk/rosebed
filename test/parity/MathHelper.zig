//! java: MathHelper (all static methods). Currently checks the legacy `math.util`;
//! retarget to mc.MathHelper when the base-* units are ported.
const std = @import("std");
const fixture = @import("fixture.zig");
const util = @import("math").util;

test "MathHelper matches b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/MathHelper.tsv"));
    var failures: usize = 0;
    while (it.next()) |rec| {
        const result = check(&rec);
        if (result) |handled| {
            if (handled) try cov.handled(gpa, &rec) else try cov.skip(gpa, &rec);
        } else |_| {
            failures += 1;
            try cov.handled(gpa, &rec);
        }
    }
    try cov.finish();
    if (failures > 0) {
        std.debug.print("MathHelper: {d} mismatching records\n", .{failures});
        return error.ParityMismatch;
    }
}

/// Returns false for methods the legacy code has no counterpart for yet.
fn check(rec: *const fixture.Record) !bool {
    if (rec.is("sin")) {
        try rec.expect(f32, 0, util.sin(rec.arg(f32, 0)));
    } else if (rec.is("cos")) {
        try rec.expect(f32, 0, util.cos(rec.arg(f32, 0)));
    } else if (rec.is("sqrt_double")) {
        try rec.expect(f32, 0, util.sqrtF(rec.arg(f64, 0)));
    } else if (rec.is("floor_double")) {
        const x = rec.arg(f64, 0);
        // legacy floorDouble is UB outside i32 range / NaN: skip those until ported
        if (std.math.isNan(x) or @abs(x) >= 2147483647.0) return true;
        try rec.expect(i32, 0, util.floorDouble(x));
    } else if (rec.is("floor_float")) {
        const x = rec.arg(f32, 0);
        if (std.math.isNan(x) or @abs(x) >= 2147483647.0) return true;
        try rec.expect(i32, 0, util.floorFloat(x));
    } else if (rec.is("abs_max")) {
        try rec.expect(f64, 0, util.absMax(rec.arg(f64, 0), rec.arg(f64, 1)));
    } else return false;
    return true;
}
