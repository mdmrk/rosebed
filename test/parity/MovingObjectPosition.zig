const std = @import("std");

const mc = @import("mc");
const MovingObjectPosition = mc.MovingObjectPosition;

const fixture = @import("fixture.zig");

fn expectHit(r: *const fixture.Record, p: MovingObjectPosition) !void {
    try r.expect(i32, 0, @backingInt(p.type_of_hit));
    try r.expect(i32, 1, p.block_x);
    try r.expect(i32, 2, p.block_y);
    try r.expect(i32, 3, p.block_z);
    try r.expect(i32, 4, p.side_hit);
    try r.expect(f64, 5, p.hit_vec.x_coord);
    try r.expect(f64, 6, p.hit_vec.y_coord);
    try r.expect(f64, 7, p.hit_vec.z_coord);
    try r.expect(bool, 8, p.entity_hit != null);
}

test "a hit on a tile or an entity records its kind, block, side and a copy of the hit point" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var it = fixture.iter(@embedFile("fixtures/MovingObjectPosition.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("tile")) {
            const v: mc.Vec3D = .createVector(r.arg(f64, 4), r.arg(f64, 5), r.arg(f64, 6));
            try expectHit(r, .initTile(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), v));
        } else if (r.is("entity")) {
            var e: mc.Entity = .{ .pos_x = r.arg(f64, 0), .pos_y = r.arg(f64, 1), .pos_z = r.arg(f64, 2) };
            const p: MovingObjectPosition = .initEntity(&e);
            try std.testing.expect(p.entity_hit.? == &e);
            try expectHit(r, p);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
