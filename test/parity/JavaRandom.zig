//! java.util.Random, as every b1.7.3 system draws from it.
const std = @import("std");
const fixture = @import("fixture.zig");
const Random = @import("world").JavaRandom; // TODO(port): move to the `java` module

test "java.util.Random matches the JVM call for call" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/JavaRandom.tsv"));
    var r: Random = .init(0);
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        if (rec.is("seed")) {
            r = .init(rec.arg(i64, 0));
        } else if (rec.is("setSeed")) {
            r.setSeed(rec.arg(i64, 0));
        } else if (rec.is("nextInt")) {
            try rec.expect(i32, 0, r.nextInt());
        } else if (rec.is("nextIntBound")) {
            try rec.expect(i32, 0, r.nextIntBound(rec.arg(i32, 0)));
        } else if (rec.is("nextLong")) {
            try rec.expect(i64, 0, r.nextLong());
        } else if (rec.is("nextFloat")) {
            try rec.expect(f32, 0, r.nextFloat());
        } else if (rec.is("nextDouble")) {
            try rec.expect(f64, 0, r.nextDouble());
        } else if (rec.is("nextBoolean")) {
            try rec.expect(bool, 0, r.nextBoolean());
        } else if (rec.is("nextGaussian")) {
            try rec.expect(f64, 0, r.nextGaussian());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
