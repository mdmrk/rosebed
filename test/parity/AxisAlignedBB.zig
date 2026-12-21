const std = @import("std");

const mc = @import("mc");
const AxisAlignedBB = mc.AxisAlignedBB;
const Vec3D = mc.Vec3D;

const fixture = @import("fixture.zig");

fn boxAt(r: *const fixture.Record, i: usize) AxisAlignedBB {
    return .getBoundingBox(r.arg(f64, i), r.arg(f64, i + 1), r.arg(f64, i + 2), r.arg(f64, i + 3), r.arg(f64, i + 4), r.arg(f64, i + 5));
}

fn expectBox(r: *const fixture.Record, actual: AxisAlignedBB) !void {
    try r.expect(f64, 0, actual.min_x);
    try r.expect(f64, 1, actual.min_y);
    try r.expect(f64, 2, actual.min_z);
    try r.expect(f64, 3, actual.max_x);
    try r.expect(f64, 4, actual.max_y);
    try r.expect(f64, 5, actual.max_z);
}

test "boxes keep b1.7.3's comparisons, NaN behaviour and ray hits" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/AxisAlignedBB.tsv"));
    var n: u32 = 0;
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        var a = boxAt(r, 0);
        if (r.is("getBoundingBox")) {
            try expectBox(r, a);
        } else if (r.is("getBoundingBoxFromPool")) {
            try expectBox(r, AxisAlignedBB.getBoundingBoxFromPool(a.min_x, a.min_y, a.min_z, a.max_x, a.max_y, a.max_z).*);
            n += 1;
            if (n % 100 == 0) AxisAlignedBB.clearBoundingBoxPool();
        } else if (r.is("setBounds")) {
            var t: AxisAlignedBB = .getBoundingBox(0, 0, 0, 0, 0, 0);
            const b = boxAt(r, 6);
            try expectBox(r, t.setBounds(b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z).*);
        } else if (r.is("addCoord")) {
            try expectBox(r, a.addCoord(r.arg(f64, 6), r.arg(f64, 7), r.arg(f64, 8)).*);
        } else if (r.is("expand")) {
            try expectBox(r, a.expand(r.arg(f64, 6), r.arg(f64, 7), r.arg(f64, 8)).*);
        } else if (r.is("getOffsetBoundingBox")) {
            try expectBox(r, a.getOffsetBoundingBox(r.arg(f64, 6), r.arg(f64, 7), r.arg(f64, 8)).*);
        } else if (r.is("calculateXOffset")) {
            const b = boxAt(r, 6);
            try r.expect(f64, 0, a.calculateXOffset(&b, r.arg(f64, 12)));
        } else if (r.is("calculateYOffset")) {
            const b = boxAt(r, 6);
            try r.expect(f64, 0, a.calculateYOffset(&b, r.arg(f64, 12)));
        } else if (r.is("calculateZOffset")) {
            const b = boxAt(r, 6);
            try r.expect(f64, 0, a.calculateZOffset(&b, r.arg(f64, 12)));
        } else if (r.is("intersectsWith")) {
            const b = boxAt(r, 6);
            try r.expect(bool, 0, a.intersectsWith(&b));
        } else if (r.is("offset")) {
            var t = a;
            try expectBox(r, t.offset(r.arg(f64, 6), r.arg(f64, 7), r.arg(f64, 8)).*);
        } else if (r.is("isVecInside")) {
            try r.expect(bool, 0, a.isVecInside(.createVector(r.arg(f64, 6), r.arg(f64, 7), r.arg(f64, 8))));
        } else if (r.is("getAverageEdgeLength")) {
            try r.expect(f64, 0, a.getAverageEdgeLength());
        } else if (r.is("getInsetBoundingBox")) {
            try expectBox(r, a.getInsetBoundingBox(r.arg(f64, 6), r.arg(f64, 7), r.arg(f64, 8)).*);
        } else if (r.is("copy")) {
            try expectBox(r, a.copy().*);
        } else if (r.is("calculateIntercept")) {
            const from = Vec3D.createVector(r.arg(f64, 6), r.arg(f64, 7), r.arg(f64, 8));
            const to = Vec3D.createVector(r.arg(f64, 9), r.arg(f64, 10), r.arg(f64, 11));
            const hit = a.calculateIntercept(from, to);
            try r.expect(bool, 0, hit != null);
            if (hit) |m| {
                try r.expect(i32, 1, m.side_hit);
                try r.expect(f64, 2, m.hit_vec.x_coord);
                try r.expect(f64, 3, m.hit_vec.y_coord);
                try r.expect(f64, 4, m.hit_vec.z_coord);
            }
        } else if (r.is("setBB")) {
            var t: AxisAlignedBB = .getBoundingBox(9, 9, 9, 9, 9, 9);
            t.setBB(&a);
            try expectBox(r, t);
        } else if (r.is("toString")) {
            const text = try a.toString(gpa);
            defer gpa.free(text);
            try r.expect([]const u8, 0, text);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
