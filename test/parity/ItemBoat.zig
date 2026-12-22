const std = @import("std");

const oop = @import("java").oop;
const mc = @import("mc");
const Item = mc.Item;
const World = mc.World;

const fixture = @import("fixture.zig");

const Ray = struct {
    kind: i32,
    log: [160]u8 = undefined,
    length: usize = 0,

    fn print(self: *Ray, comptime fmt: []const u8, args: anytype) void {
        const s = std.fmt.bufPrint(self.log[self.length..], fmt, args) catch unreachable;
        self.length += s.len;
    }

    fn trace(p: *anyopaque, a: mc.Vec3D, b: mc.Vec3D, liquids: bool) ?mc.MovingObjectPosition {
        const self: *Ray = @ptrCast(@alignCast(p));
        for ([_]f64{ a.x_coord, a.y_coord, a.z_coord, b.x_coord, b.y_coord, b.z_coord }) |d| {
            self.print("{x:0>16},", .{@as(u64, @bitCast(d))});
        }
        self.print("{}", .{liquids});
        if (self.kind == 0) return null;
        var hit: mc.MovingObjectPosition = .initTile(1, 2, 3, 1, .createVector(0, 0, 0));
        if (self.kind == 1) hit.type_of_hit = .entity;
        return hit;
    }
};

test "a boat item casts its ray like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var vtable: World.Hooks.VTable = undefined;
    vtable.rayTraceBlocks_do = Ray.trace;
    var item: mc.ItemBoat = undefined;
    defer Item.itemsList[1256] = null;
    var it = fixture.iter(@embedFile("fixtures/ItemBoat.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            item.init(r.arg(i32, 0));
            try r.expect(i32, 0, item.base.getItemStackLimit());
        } else if (r.is("use")) {
            var ray: Ray = .{ .kind = r.arg(i32, 11) };
            var world: World = .{ .rand = .init(0), .hooks = .{ .ptr = &ray, .vtable = &vtable } };
            world.multiplayer_world = r.arg(bool, 12);
            world.singleplayer_world = r.arg(bool, 12);
            var player: mc.EntityPlayer = .{};
            const e = &player.base.base;
            e.prev_rotation_pitch = r.arg(f32, 0);
            e.rotation_pitch = r.arg(f32, 1);
            e.prev_rotation_yaw = r.arg(f32, 2);
            e.rotation_yaw = r.arg(f32, 3);
            e.prev_pos_x = r.arg(f64, 4);
            e.pos_x = r.arg(f64, 5);
            e.prev_pos_y = r.arg(f64, 6);
            e.pos_y = r.arg(f64, 7);
            e.prev_pos_z = r.arg(f64, 8);
            e.pos_z = r.arg(f64, 9);
            e.y_offset = r.arg(f32, 10);
            var stack: mc.ItemStack = .init(item.base.shifted_index, 1, 0);
            const result = oop.virtual(Item, "onItemRightClick", &item.base, .{ &stack, &world, &player });
            try r.expect(bool, 0, result == &stack);
            try r.expect(i32, 1, stack.stack_size);
            try r.expect([]const u8, 2, ray.log[0..ray.length]);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
