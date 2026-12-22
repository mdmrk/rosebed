const std = @import("std");

const oop = @import("java").oop;
const mc = @import("mc");
const Item = mc.Item;
const World = mc.World;

const fixture = @import("fixture.zig");

const House = struct {
    x: i32,
    floor: i32,
    z: i32,
    salt: i32,
    world: *World = undefined,
    log: [256]u8 = undefined,
    length: usize = 0,

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const self: *House = @ptrCast(@alignCast(p));
        const n = @mod(x *% 7 +% y *% 3 +% z *% 5 +% self.salt *% (x +% 2 *% z +% y +% 1), 11);
        if (y == self.floor) return if (n == 0) 0 else if (n == 1) 20 else 1;
        if (x == self.x and z == self.z) return if (n == 0) 1 else 0;
        return switch (n) {
            0, 4 => 1,
            1 => 64,
            2 => 71,
            3 => 20,
            else => 0,
        };
    }

    fn print(self: *House, comptime fmt: []const u8, args: anytype) void {
        const s = std.fmt.bufPrint(self.log[self.length..], fmt, args) catch unreachable;
        self.length += s.len;
    }

    fn set(p: *anyopaque, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
        const self: *House = @ptrCast(@alignCast(p));
        self.print("set({d},{d},{d},{d},{d},{});", .{ x, y, z, id, meta, self.world.editing_blocks });
        return true;
    }

    fn notify(p: *anyopaque, x: i32, y: i32, z: i32, id: i32) void {
        const self: *House = @ptrCast(@alignCast(p));
        self.print("notify({d},{d},{d},{d},{});", .{ x, y, z, id, self.world.editing_blocks });
    }
};

test "a door is placed like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    const Block = mc.Block;
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    mc.Material.clinit();
    mc.Blocks.clinit();
    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = House.getBlockId;
    vtable.setBlockAndMetadataWithNotify = House.set;
    vtable.notifyBlocksOfNeighborChange = House.notify;
    var doors: [2]mc.ItemDoor = undefined;
    defer Item.itemsList[1256] = null;
    defer Item.itemsList[1257] = null;
    var it = fixture.iter(@embedFile("fixtures/ItemDoor.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            const door = &doors[@intCast(r.arg(i32, 0) - 1000)];
            door.init(r.arg(i32, 0), if (r.arg(bool, 1)) mc.Material.wood else mc.Material.iron);
            try r.expect(i32, 0, door.base.getItemStackLimit());
        } else if (r.is("use")) {
            var house: House = .{ .x = r.arg(i32, 0), .floor = r.arg(i32, 1), .z = r.arg(i32, 2), .salt = r.arg(i32, 5) };
            var world: World = .{ .rand = .init(0), .hooks = .{ .ptr = &house, .vtable = &vtable } };
            house.world = &world;
            house.print("-", .{});
            var player: mc.EntityPlayer = .{};
            player.base.base.rotation_yaw = r.arg(f32, 4);
            const door = &doors[@intCast(r.arg(i32, 6))];
            var stack: mc.ItemStack = .init(door.base.shifted_index, 5, 0);
            const used = oop.virtual(Item, "onItemUse", &door.base, .{ &stack, &player, &world, house.x, house.floor, house.z, r.arg(i32, 3) });
            try r.expect(bool, 0, used);
            try r.expect(i32, 1, stack.stack_size);
            try r.expect([]const u8, 2, house.log[0..house.length]);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
