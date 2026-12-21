const std = @import("std");

const Vec3D = @import("mc").Vec3D;

const fixture = @import("fixture.zig");

fn expectVec(r: *const fixture.Record, actual: ?Vec3D) !void {
    try r.expect(bool, 0, actual != null);
    const v = actual orelse return;
    try r.expect(f64, 1, v.x_coord);
    try r.expect(f64, 2, v.y_coord);
    try r.expect(f64, 3, v.z_coord);
}

test "vectors keep b1.7.3's signed zeros, rounding and misses" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/Vec3D.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        const d = struct {
            fn at(rr: *const fixture.Record, i: usize) f64 {
                return rr.arg(f64, i);
            }
        }.at;
        const a = Vec3D.createVectorHelper(d(r, 0), d(r, 1), d(r, 2));
        const b = if (r.n_args >= 6) Vec3D.createVector(d(r, 3), d(r, 4), d(r, 5)) else a;
        if (r.is("createVectorHelper")) {
            try expectVec(r, a);
        } else if (r.is("createVector")) {
            try expectVec(r, Vec3D.createVector(d(r, 0), d(r, 1), d(r, 2)));
        } else if (r.is("subtract")) {
            try expectVec(r, a.subtract(b));
        } else if (r.is("normalize")) {
            try expectVec(r, a.normalize());
        } else if (r.is("crossProduct")) {
            try expectVec(r, a.crossProduct(b));
        } else if (r.is("addVector")) {
            try expectVec(r, a.addVector(d(r, 3), d(r, 4), d(r, 5)));
        } else if (r.is("distanceTo")) {
            try r.expect(f64, 0, a.distanceTo(b));
        } else if (r.is("squareDistanceTo")) {
            try r.expect(f64, 0, a.squareDistanceTo(b));
        } else if (r.is("squareDistanceToPoint")) {
            try r.expect(f64, 0, a.squareDistanceToPoint(d(r, 3), d(r, 4), d(r, 5)));
        } else if (r.is("lengthVector")) {
            try r.expect(f64, 0, a.lengthVector());
        } else if (r.is("getIntermediateWithXValue")) {
            try expectVec(r, a.getIntermediateWithXValue(b, d(r, 6)));
        } else if (r.is("getIntermediateWithYValue")) {
            try expectVec(r, a.getIntermediateWithYValue(b, d(r, 6)));
        } else if (r.is("getIntermediateWithZValue")) {
            try expectVec(r, a.getIntermediateWithZValue(b, d(r, 6)));
        } else if (r.is("rotateAroundX")) {
            var c = Vec3D.createVector(d(r, 0), d(r, 1), d(r, 2));
            c.rotateAroundX(r.arg(f32, 3));
            try expectVec(r, c);
        } else if (r.is("rotateAroundY")) {
            var c = Vec3D.createVector(d(r, 0), d(r, 1), d(r, 2));
            c.rotateAroundY(r.arg(f32, 3));
            try expectVec(r, c);
        } else if (r.is("toString")) {
            const text = try a.toString(gpa);
            defer gpa.free(text);
            try r.expect([]const u8, 0, text);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
