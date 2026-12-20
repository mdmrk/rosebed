const std = @import("std");

const java = @import("java");

const fixture = @import("fixture.zig");

const M = java.Math;
const SM = java.StrictMath;

test "Math and StrictMath match the JVM bit for bit" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/JavaMath.tsv"));
    var bad: usize = 0;
    while (it.next()) |rec| {
        check(&rec, &cov, gpa) catch |e| switch (e) {
            error.ParityMismatch => bad += 1,
            else => return e,
        };
    }
    try cov.finish();
    if (bad > 0) {
        std.debug.print("JavaMath: {d} mismatching records\n", .{bad});
        return error.ParityMismatch;
    }
}

fn check(rec: *const fixture.Record, cov: *fixture.Coverage, gpa: std.mem.Allocator) !void {
    try cov.handled(gpa, rec);
    if (rec.is("Math.sin")) return rec.expect(f64, 0, M.sin(rec.arg(f64, 0)));
    if (rec.is("Math.cos")) return rec.expect(f64, 0, M.cos(rec.arg(f64, 0)));
    if (rec.is("StrictMath.sin")) return rec.expect(f64, 0, SM.sin(rec.arg(f64, 0)));
    if (rec.is("StrictMath.cos")) return rec.expect(f64, 0, SM.cos(rec.arg(f64, 0)));
    if (rec.is("Math.atan")) return rec.expect(f64, 0, M.atan(rec.arg(f64, 0)));
    if (rec.is("Math.atan2")) return rec.expect(f64, 0, M.atan2(rec.arg(f64, 0), rec.arg(f64, 1)));
    if (rec.is("StrictMath.log")) return rec.expect(f64, 0, SM.log(rec.arg(f64, 0)));
    if (rec.is("Math.log")) return rec.expect(f64, 0, M.log(rec.arg(f64, 0)));
    if (rec.is("Math.sqrt")) return rec.expect(f64, 0, M.sqrt(rec.arg(f64, 0)));
    if (rec.is("Math.pow")) return rec.expect(f64, 0, M.pow(rec.arg(f64, 0), rec.arg(f64, 1)));
    if (rec.is("StrictMath.pow")) return rec.expect(f64, 0, SM.pow(rec.arg(f64, 0), rec.arg(f64, 1)));
    if (rec.is("Math.ceil")) return rec.expect(f64, 0, M.ceil(rec.arg(f64, 0)));
    if (rec.is("Math.floor")) return rec.expect(f64, 0, M.floor(rec.arg(f64, 0)));
    if (rec.is("Math.round.d")) return rec.expect(i64, 0, M.round(rec.arg(f64, 0)));
    if (rec.is("Math.round.f")) return rec.expect(i32, 0, M.roundf(rec.arg(f32, 0)));
    try cov.skip(gpa, rec);
}
