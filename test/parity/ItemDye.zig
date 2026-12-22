const std = @import("std");

const oop = @import("java").oop;
const mc = @import("mc");
const Item = mc.Item;
const World = mc.World;

const fixture = @import("fixture.zig");

const Meadow = struct {
    x: i32,
    y: i32,
    z: i32,
    clicked: i32,
    salt: i32,
    hash: i32 = 0,
    count: i32 = 0,

    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const self: *Meadow = @ptrCast(@alignCast(p));
        if (x == self.x and y == self.y and z == self.z) return self.clicked;
        const n = @mod(x *% 7 +% y *% 3 +% z *% 5 +% self.salt *% (x +% 2 *% z +% 1), 13);
        if (y <= self.y) return if (n == 0) 0 else if (n == 1) 1 else 2;
        return if (n == 0) 1 else if (n == 1) 2 else if (n == 2) 20 else 0;
    }

    fn add(p: *anyopaque, values: []const i32) void {
        const self: *Meadow = @ptrCast(@alignCast(p));
        self.count += 1;
        for (values) |v| self.hash = self.hash *% 31 +% v;
    }

    fn setBoth(p: *anyopaque, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
        add(p, &.{ 1, x, y, z, id, meta });
        return true;
    }

    fn setId(p: *anyopaque, x: i32, y: i32, z: i32, id: i32) bool {
        add(p, &.{ 2, x, y, z, id });
        return true;
    }

    fn setMeta(p: *anyopaque, x: i32, y: i32, z: i32, meta: i32) void {
        add(p, &.{ 3, x, y, z, meta });
    }
};

test "dyes are named, drawn and used as bone meal like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    const Block = mc.Block;
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify, Item.itemRand };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify, Item.itemRand = saved;
    Block.blocksList = @splat(null);
    mc.Material.clinit();
    mc.Blocks.clinit();
    var vtable: World.Hooks.VTable = undefined;
    vtable.getBlockId = Meadow.getBlockId;
    vtable.setBlockAndMetadataWithNotify = Meadow.setBoth;
    vtable.setBlockWithNotify = Meadow.setId;
    vtable.setBlockMetadataWithNotify = Meadow.setMeta;
    var item: mc.ItemDye = undefined;
    defer Item.itemsList[1256] = null;
    var it = fixture.iter(@embedFile("fixtures/ItemDye.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            item.init(r.arg(i32, 0));
            try r.expect(i32, 0, item.base.getItemStackLimit());
            try r.expect(i32, 1, item.base.getMaxDamage());
            try r.expect(bool, 2, item.base.getHasSubtypes());
        } else if (r.is("table")) {
            const i: usize = @intCast(r.arg(i32, 0));
            try r.expect([]const u8, 0, mc.ItemDye.dyeColors[i]);
            try r.expect(i32, 1, mc.ItemDye.field_31002_bk[i]);
        } else if (r.is("name") or r.is("named")) {
            if (r.is("named")) _ = item.base.setItemName("dyePowder");
            var stack: mc.ItemStack = .init(item.base.shifted_index, 1, r.arg(i32, 0));
            try r.expect([]const u8, 0, oop.virtual(Item, "getItemNameIS", &item.base, .{&stack}).?);
        } else if (r.is("icon")) {
            _ = item.base.setIconCoord(14, 4);
            try r.expect(i32, 0, oop.virtual(Item, "getIconFromDamage", &item.base, .{r.arg(i32, 0)}));
        } else if (r.is("use")) {
            var meadow: Meadow = .{ .x = r.arg(i32, 0), .y = r.arg(i32, 1), .z = r.arg(i32, 2), .clicked = r.arg(i32, 3), .salt = r.arg(i32, 4) };
            var world: World = .{ .rand = .init(0), .hooks = .{ .ptr = &meadow, .vtable = &vtable } };
            world.multiplayer_world = r.arg(bool, 5);
            world.singleplayer_world = r.arg(bool, 5);
            Item.itemRand.setSeed(r.arg(i64, 7));
            var player: mc.EntityPlayer = .{};
            var stack: mc.ItemStack = .init(item.base.shifted_index, 5, r.arg(i32, 6));
            const used = oop.virtual(Item, "onItemUse", &item.base, .{ &stack, &player, &world, meadow.x, meadow.y, meadow.z, 1 });
            try r.expect(bool, 0, used);
            try r.expect(i32, 1, stack.stack_size);
            try r.expect(i32, 2, meadow.count);
            try r.expect(i32, 3, meadow.hash);
            try r.expect(i32, 4, Item.itemRand.nextInt());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
