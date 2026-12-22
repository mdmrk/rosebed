const std = @import("std");

const oop = @import("java").oop;
const mc = @import("mc");
const Item = mc.Item;
const World = mc.World;
const Block = mc.Block;

const fixture = @import("fixture.zig");

const Sound = struct {
    log: [128]u8 = undefined,
    length: usize = 0,

    fn soundAt(p: *anyopaque, _: *mc.Entity, name: []const u8, volume: f32, pitch: f32) void {
        const self: *Sound = @ptrCast(@alignCast(p));
        const v: i32 = @bitCast(volume);
        const q: i32 = @bitCast(pitch);
        const s = std.fmt.bufPrint(self.log[self.length..], "{s},{d},{d}", .{ name, v, q }) catch unreachable;
        self.length += s.len;
    }
};

test "the items of items-3 act like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify, Item.itemRand };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify, Item.itemRand = saved;
    Block.blocksList = @splat(null);
    mc.Material.clinit();
    mc.Blocks.clinit();

    var axes: [5]mc.ItemAxe = undefined;
    var pickaxes: [5]mc.ItemPickaxe = undefined;
    var spades: [5]mc.ItemSpade = undefined;
    var swords: [5]mc.ItemSword = undefined;
    var cloth: mc.ItemCloth = undefined;
    var leaves: mc.ItemLeaves = undefined;
    var log: mc.ItemLog = undefined;
    var cookie: mc.ItemCookie = undefined;
    var snowball: mc.ItemSnowball = undefined;
    defer {
        @memset(Item.itemsList[1456..1488], null);
        for ([_]usize{ 17, 18, 35 }) |i| Item.itemsList[i] = null;
    }
    var items: [25]*Item = undefined;
    for (mc.EnumToolMaterial.values(), 0..) |material, m| {
        const i: i32 = @intCast(m);
        axes[m].init(1200 + i, material);
        pickaxes[m].init(1205 + i, material);
        spades[m].init(1210 + i, material);
        swords[m].init(1215 + i, material);
        items[m] = &axes[m].base.base;
        items[5 + m] = &pickaxes[m].base.base;
        items[10 + m] = &spades[m].base.base;
        items[15 + m] = &swords[m].base;
    }
    cloth.init(35 - 256);
    leaves.init(18 - 256);
    log.init(17 - 256);
    cookie.init(1230, 1, false, 8);
    snowball.init(1231);
    items[20..25].* = .{ &cloth.base.base, &leaves.base.base, &log.base.base, &cookie.base.base, &snowball.base };

    var vtable: World.Hooks.VTable = undefined;
    vtable.playSoundAtEntity = Sound.soundAt;

    var it = fixture.iter(@embedFile("fixtures/Items3.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            const item = items[@intCast(r.arg(i32, 0))];
            try r.expect(i32, 0, item.getItemStackLimit());
            try r.expect(i32, 1, item.getMaxDamage());
            try r.expect(bool, 2, item.getHasSubtypes());
            try r.expect(bool, 3, oop.virtual(Item, "isFull3D", item, .{}));
        } else if (r.is("block")) {
            var stack: mc.ItemStack = .init(items[@intCast(r.arg(i32, 0))].shifted_index, 1, 0);
            const block = Block.blocksList[@intCast(r.arg(i32, 1))].?;
            try r.expect(bool, 0, stack.canHarvestBlock(block));
            try r.expect(f32, 1, stack.getStrVsBlock(block));
        } else if (r.is("use")) {
            const item = items[@intCast(r.arg(i32, 0))];
            var player: mc.EntityPlayer = .{};
            var stack: mc.ItemStack = .init(item.shifted_index, 1, 0);
            const hit = oop.virtual(Item, "hitEntity", item, .{ &stack, &player.base, &player.base });
            const after_hit = stack.getItemDamage();
            const destroyed = oop.virtual(Item, "onBlockDestroyed", item, .{ &stack, 1, 2, 3, 4, &player.base });
            try r.expect(i32, 0, stack.getDamageVsEntity(&player.base.base));
            try r.expect(bool, 1, hit);
            try r.expect(i32, 2, after_hit);
            try r.expect(bool, 3, destroyed);
            try r.expect(i32, 4, stack.getItemDamage());
        } else if (r.is("meta")) {
            const item = items[@intCast(r.arg(i32, 0))];
            const d = r.arg(i32, 1);
            var stack: mc.ItemStack = .init(item.shifted_index, 1, d);
            try r.expect(i32, 0, oop.virtual(Item, "getIconFromDamage", item, .{d}));
            try r.expect(i32, 1, oop.virtual(Item, "getPlacedBlockMetadata", item, .{d}));
            try r.expect(i32, 2, oop.virtual(Item, "getColorFromDamage", item, .{d}));
            try r.expect([]const u8, 3, stack.getItemName().?);
        } else if (r.is("cookie")) {
            try r.expect(i32, 0, cookie.base.getHealAmount());
            try r.expect(bool, 1, cookie.base.getIsWolfsFavoriteMeat());
        } else if (r.is("throw")) {
            var sound: Sound = .{};
            var world: World = .{ .rand = .init(0), .hooks = .{ .ptr = &sound, .vtable = &vtable } };
            world.multiplayer_world = true;
            world.singleplayer_world = true;
            var player: mc.EntityPlayer = .{};
            var stack: mc.ItemStack = .init(snowball.base.shifted_index, r.arg(i32, 0), 0);
            Item.itemRand.setSeed(r.arg(i64, 1));
            _ = stack.useItemRightClick(&world, &player);
            try r.expect(i32, 0, stack.stack_size);
            try r.expect([]const u8, 1, sound.log[0..sound.length]);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
