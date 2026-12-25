const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

test "buffers, lights, render lists, frustum tests and colorizers are those of b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var list: mc.RenderList = try .init(gpa);
    defer list.deinit(gpa);
    var full: mc.RenderList = try .init(gpa);
    defer full.deinit(gpa);
    var current = &list;

    var helper: mc.ClippingHelper = .init();
    var frustrum: mc.Frustrum = .{ .clipping_helper = &helper };

    var grass: [65536]i32 = undefined;
    var foliage: [65536]i32 = undefined;
    for (&grass, &foliage, 0..) |*g, *f, i| {
        g.* = @intCast(i * 31 + 7);
        f.* = -@as(i32, @intCast(i));
    }
    mc.ColorizerGrass.func_28181_a(&grass);
    mc.ColorizerFoliage.func_28152_a(&foliage);
    defer mc.ColorizerGrass.clinit();
    defer mc.ColorizerFoliage.clinit();

    var it = fixture.iter(@embedFile("fixtures/RenderMath.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("intBuffer")) {
            const b = try mc.GLAllocation.createDirectIntBuffer(gpa, r.arg(i32, 0));
            defer b.deinit(gpa);
            try r.expect(i32, 0, b.capacity());
            try r.expect(i32, 1, b.position);
            try r.expect(i32, 2, b.limit);
        } else if (r.is("floatBuffer")) {
            const b = try mc.GLAllocation.createDirectFloatBuffer(gpa, r.arg(i32, 0));
            defer b.deinit(gpa);
            try r.expect(i32, 0, b.capacity());
            try r.expect(i32, 1, b.position);
            try r.expect(i32, 2, b.limit);
        } else if (r.is("negative")) {
            try std.testing.expectError(error.IllegalArgument, mc.GLAllocation.createDirectIntBuffer(gpa, r.arg(i32, 0)));
        } else if (r.is("floatLight")) {
            const b = mc.RenderHelper.func_1156_a(r.arg(f32, 0), r.arg(f32, 1), r.arg(f32, 2), r.arg(f32, 3));
            try r.expect(i32, 0, b.position);
            try r.expect(i32, 1, b.limit);
            for (0..4) |i| try r.expect(f32, 2 + i, b.data[i]);
        } else if (r.is("doubleLight")) {
            const b = mc.RenderHelper.func_1157_a(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f64, 3));
            for (0..4) |i| try r.expect(f32, i, b.data[i]);
        } else if (r.is("at")) {
            try r.expect(bool, 0, current.func_862_a(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2)));
        } else if (r.is("flush")) {
            current.func_860_a();
        } else if (r.is("state")) {
            try r.expect(i32, 0, current.field_1236_g.position);
            try r.expect(i32, 1, current.field_1236_g.limit);
            try r.expect(bool, 2, current.field_1235_h);
            try r.expect(bool, 3, current.field_1234_i);
            try r.expect(f32, 4, current.field_1239_d);
            try r.expect(f32, 5, current.field_1238_e);
            try r.expect(f32, 6, current.field_1237_f);
        } else if (r.is("begin")) {
            current.func_861_a(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(f64, 3), r.arg(f64, 4), r.arg(f64, 5));
        } else if (r.is("end")) {
            current.func_859_b();
        } else if (r.is("fill")) {
            current = &full;
            for (0..65536) |i| try full.func_858_a(@intCast(i));
        } else if (r.is("overflow")) {
            try std.testing.expectError(error.BufferOverflow, full.func_858_a(1));
        } else if (r.is("plane")) {
            const p: usize = @intCast(r.arg(i32, 0));
            for (0..4) |c| helper.frustum[p][c] = r.arg(f32, 1 + c);
        } else if (r.is("normalize")) {
            const p: usize = @intCast(r.arg(i32, 0));
            mc.ClippingHelperImpl.normalize(&helper.frustum, p);
            for (0..4) |c| try r.expect(f32, c, helper.frustum[p][c]);
        } else if (r.is("position")) {
            frustrum.interface().setPosition(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
        } else if (r.is("box")) {
            var v: [6]f64 = undefined;
            for (&v, 0..) |*c, i| c.* = r.arg(f64, i);
            try r.expect(bool, 0, helper.isBoxInFrustum(v[0], v[1], v[2], v[3], v[4], v[5]));
            try r.expect(bool, 1, frustrum.isBoxInFrustum(v[0], v[1], v[2], v[3], v[4], v[5]));
            const box = mc.AxisAlignedBB.getBoundingBox(v[0], v[1], v[2], v[3], v[4], v[5]);
            try r.expect(bool, 2, frustrum.interface().isBoundingBoxInFrustum(&box));
        } else if (r.is("grass")) {
            try r.expect(i32, 0, mc.ColorizerGrass.getGrassColor(r.arg(f64, 0), r.arg(f64, 1)));
        } else if (r.is("foliage")) {
            try r.expect(i32, 0, mc.ColorizerFoliage.getFoliageColor(r.arg(f64, 0), r.arg(f64, 1)));
        } else if (r.is("constants")) {
            try r.expect(i32, 0, mc.ColorizerFoliage.getFoliageColorPine());
            try r.expect(i32, 1, mc.ColorizerFoliage.getFoliageColorBirch());
            try r.expect(i32, 2, mc.ColorizerFoliage.func_31073_c());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
