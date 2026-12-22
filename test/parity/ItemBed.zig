const std = @import("std");

const oop = @import("java").oop;
const mc = @import("mc");
const Item = mc.Item;
const World = mc.World;

const fixture = @import("fixture.zig");

const Bed = struct {
    floor: i32,
    salt: i32,
    log: [128]u8 = undefined,
    length: usize = 0,

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const self: *Bed = @ptrCast(@alignCast(p));
        const n = @mod(x *% 7 +% y *% 3 +% z *% 5 +% self.salt *% (x +% 2 *% z +% 1), 11);
        if (y == self.floor) return if (n == 0) 0 else if (n == 1) 20 else 1;
        return if (n == 0) 1 else if (n == 1) 20 else 0;
    }

    fn set(p: *anyopaque, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
        const self: *Bed = @ptrCast(@alignCast(p));
        const s = std.fmt.bufPrint(self.log[self.length..], "set({d},{d},{d},{d},{d}) ", .{ x, y, z, id, meta }) catch unreachable;
        self.length += s.len;
        return true;
    }
};

test "a bed is placed like b1.7.3" {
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
    vtable.getBlockId = Bed.getBlockId;
    vtable.setBlockAndMetadataWithNotify = Bed.set;
    var item: mc.ItemBed = undefined;
    defer Item.itemsList[1256] = null;
    var it = fixture.iter(@embedFile("fixtures/ItemBed.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            item.init(r.arg(i32, 0));
            try r.expect(i32, 0, item.base.getItemStackLimit());
        } else if (r.is("use")) {
            var bed: Bed = .{ .floor = r.arg(i32, 1), .salt = r.arg(i32, 5) };
            var world: World = .{ .rand = .init(0), .hooks = .{ .ptr = &bed, .vtable = &vtable } };
            var player: mc.EntityPlayer = .{};
            player.base.base.rotation_yaw = r.arg(f32, 4);
            var stack: mc.ItemStack = .init(item.base.shifted_index, 5, 0);
            const used = oop.virtual(Item, "onItemUse", &item.base, .{ &stack, &player, &world, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3) });
            try r.expect(bool, 0, used);
            try r.expect(i32, 1, stack.stack_size);
            try r.expect([]const u8, 2, bed.log[0..bed.length]);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
