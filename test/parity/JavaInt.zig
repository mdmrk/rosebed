const std = @import("std");

const J = @import("java").int;

const fixture = @import("fixture.zig");

test "int conversions and operators match the JVM" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/JavaInt.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("d2i")) try r.expect(i32, 0, J.d2i(r.arg(f64, 0))) else if (r.is("d2l")) try r.expect(i64, 0, J.d2l(r.arg(f64, 0))) else if (r.is("f2i")) try r.expect(i32, 0, J.f2i(r.arg(f32, 0))) else if (r.is("f2l")) try r.expect(i64, 0, J.f2l(r.arg(f32, 0))) else if (r.is("d2f")) try r.expect(f32, 0, @floatCast(r.arg(f64, 0))) else if (r.is("i2b")) try r.expect(i32, 0, J.i2b(r.arg(i32, 0))) else if (r.is("i2s")) try r.expect(i32, 0, J.i2s(r.arg(i32, 0))) else if (r.is("i2c")) try r.expect(i32, 0, J.i2c(r.arg(i32, 0))) else if (r.is("i2f")) try r.expect(f32, 0, @floatFromInt(r.arg(i32, 0))) else if (r.is("iadd")) try r.expect(i32, 0, r.arg(i32, 0) +% r.arg(i32, 1)) else if (r.is("imul")) try r.expect(i32, 0, r.arg(i32, 0) *% r.arg(i32, 1)) else if (r.is("idiv")) try r.expect(i32, 0, J.idiv(r.arg(i32, 0), r.arg(i32, 1))) else if (r.is("irem")) try r.expect(i32, 0, J.irem(r.arg(i32, 0), r.arg(i32, 1))) else if (r.is("ishl")) try r.expect(i32, 0, J.ishl(r.arg(i32, 0), r.arg(i32, 1))) else if (r.is("ishr")) try r.expect(i32, 0, J.ishr(r.arg(i32, 0), r.arg(i32, 1))) else if (r.is("iushr")) try r.expect(i32, 0, J.iushr(r.arg(i32, 0), r.arg(i32, 1))) else if (r.is("lmul")) try r.expect(i64, 0, r.arg(i64, 0) *% r.arg(i64, 1)) else if (r.is("ldiv")) try r.expect(i64, 0, J.ldiv(r.arg(i64, 0), r.arg(i64, 1))) else if (r.is("lrem")) try r.expect(i64, 0, J.lrem(r.arg(i64, 0), r.arg(i64, 1))) else if (r.is("lshl")) try r.expect(i64, 0, J.lshl(r.arg(i64, 0), r.arg(i32, 1))) else if (r.is("lshr")) try r.expect(i64, 0, J.lshr(r.arg(i64, 0), r.arg(i32, 1))) else if (r.is("lushr")) try r.expect(i64, 0, J.lushr(r.arg(i64, 0), r.arg(i32, 1))) else if (r.is("l2i")) try r.expect(i32, 0, J.l2i(r.arg(i64, 0))) else if (r.is("l2f")) try r.expect(f32, 0, @floatFromInt(r.arg(i64, 0))) else if (r.is("l2d")) try r.expect(f64, 0, @floatFromInt(r.arg(i64, 0))) else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
