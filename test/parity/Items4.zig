const std = @import("std");

const oop = @import("java").oop;
const mc = @import("mc");
const Item = mc.Item;
const Block = mc.Block;

const fixture = @import("fixture.zig");

test "the items of items-4 act like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    mc.Material.clinit();
    mc.Blocks.clinit();

    var piston: mc.ItemPiston = undefined;
    var sticky: mc.ItemPiston = undefined;
    var sapling: mc.ItemSapling = undefined;
    var slab: mc.ItemSlab = undefined;
    var soup: mc.ItemSoup = undefined;
    defer {
        Item.itemsList[1496] = null;
        for ([_]usize{ 6, 29, 33, 44 }) |i| Item.itemsList[i] = null;
    }
    piston.init(33 - 256);
    sticky.init(29 - 256);
    sapling.init(6 - 256);
    slab.init(44 - 256);
    soup.init(1240, 10);
    const items = [_]*Item{ &piston.base.base, &sticky.base.base, &sapling.base.base, &slab.base.base, &soup.base.base };

    var it = fixture.iter(@embedFile("fixtures/Items4.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            const item = items[@intCast(r.arg(i32, 0))];
            try r.expect(i32, 0, item.shifted_index);
            try r.expect(i32, 1, item.getItemStackLimit());
            try r.expect(i32, 2, item.getMaxDamage());
            try r.expect(bool, 3, item.getHasSubtypes());
        } else if (r.is("meta")) {
            const item = items[@intCast(r.arg(i32, 0))];
            const d = r.arg(i32, 1);
            try r.expect(i32, 0, oop.virtual(Item, "getIconFromDamage", item, .{d}));
            try r.expect(i32, 1, oop.virtual(Item, "getPlacedBlockMetadata", item, .{d}));
        } else if (r.is("name")) {
            const item = items[@intCast(r.arg(i32, 0))];
            var stack: mc.ItemStack = .init(item.shifted_index, 1, r.arg(i32, 1));
            try r.expect([]const u8, 0, stack.getItemName().?);
        } else if (r.is("food")) {
            try r.expect(i32, 0, soup.base.getHealAmount());
            try r.expect(bool, 1, soup.base.getIsWolfsFavoriteMeat());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
