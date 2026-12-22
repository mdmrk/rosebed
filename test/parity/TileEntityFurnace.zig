const std = @import("std");

const mc = @import("mc");
const Block = mc.Block;
const Item = mc.Item;
const TileEntityFurnace = mc.TileEntityFurnace;
const World = mc.World;

const fixture = @import("fixture.zig");
const inventory = @import("TileEntityChest.zig").inventory;

var items: [32]Item = undefined;

test "furnace inventory, burn times, progress and NBT match b1.7.3" {
    const gpa = std.testing.allocator;
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify, Item.itemsList };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify, Item.itemsList = saved;
    Block.blocksList = @splat(null);
    Item.itemsList = @splat(null);
    mc.Material.clinit();
    mc.Blocks.clinit();

    var count: usize = 0;
    var te: *TileEntityFurnace = undefined;
    var it = fixture.iter(@embedFile("fixtures/TileEntityFurnace.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("item")) {
            items[count].init(.plain, r.arg(i32, 0) - 256);
            count += 1;
        } else if (r.is("scaled")) {
            te.furnace_burn_time = r.arg(i32, 0);
            te.current_item_burn_time = r.arg(i32, 1);
            te.furnace_cook_time = r.arg(i32, 2);
            try r.expect(i32, 0, te.getCookProgressScaled(r.arg(i32, 3)));
            try r.expect(i32, 1, te.getBurnTimeRemainingScaled(r.arg(i32, 3)));
            try r.expect(bool, 2, te.isBurning());
            try r.expect(i32, 3, te.current_item_burn_time);
        } else if (r.is("update")) {
            var world: World = undefined;
            world.multiplayer_world = r.arg(bool, 3);
            world.singleplayer_world = r.arg(bool, 3);
            te.base.world_obj = &world;
            defer te.base.world_obj = null;
            te.furnace_burn_time = r.arg(i32, 0);
            te.current_item_burn_time = r.arg(i32, 1);
            te.furnace_cook_time = r.arg(i32, 2);
            // onInventoryChanged would reach the world stub.
            te.setInventorySlotContents(0, null);
            te.updateEntity();
            te.smeltItem();
            try r.expect(i32, 0, te.furnace_burn_time);
            try r.expect(i32, 1, te.current_item_burn_time);
            try r.expect(i32, 2, te.furnace_cook_time);
        } else if (!try inventory(TileEntityFurnace, arena.allocator(), &te, r)) try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
