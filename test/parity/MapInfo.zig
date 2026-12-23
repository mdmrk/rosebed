const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const MapData = mc.MapData;

test "a server sends each viewer of a map what b1.7.3 sends" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var held: mc.ItemStack = .init(358, 1, 0);
    var world: mc.World = .{ .rand = .init(0) };
    var players: [3]mc.EntityPlayer = undefined;
    var map = try MapData.init(gpa, "map_0");
    defer map.destroy();

    var it = fixture.iter(@embedFile("fixtures/MapInfo.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("map")) {
            map.destroy();
            map = try MapData.init(gpa, "map_0");
            const round: usize = @intCast(r.arg(i32, 0));
            for (map.colors, 0..) |*c, i| c.* = @bitCast(@as(u8, @truncate(i *% 31 +% round)));
            for (&players, 0..) |*p, i| {
                p.* = .{};
                p.base.base.entity_id = @intCast(i + 1);
                p.inventory.main_inventory[0] = &held;
            }
        } else if (r.is("tick")) {
            const p = &players[@intCast(r.arg(i32, 0))];
            p.base.base.pos_x = r.arg(f64, 1);
            p.base.base.pos_z = r.arg(f64, 2);
            p.base.base.rotation_yaw = r.arg(f32, 3);
            map.func_28169_a(p, &held);
        } else if (r.is("column")) {
            map.func_28170_a(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
        } else if (r.is("send")) {
            const bytes = map.func_28154_a(&held, &world, &players[@intCast(r.arg(i32, 0))]);
            defer if (bytes) |b| gpa.free(b);
            if (bytes) |b| {
                try r.expect(i32, 0, @intCast(b.len));
                try r.expectHashBytes(1, b);
            } else try r.expect(i32, 0, -1);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
