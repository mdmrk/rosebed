const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const IInventory = mc.IInventory;
const Item = mc.Item;
const ItemStack = mc.ItemStack;
const Player = mc.EntityPlayer;
const Slot = mc.Slot;
const StatBase = mc.StatBase;
const AchievementList = mc.AchievementList;
const StatList = mc.StatList;
const Container = mc.InventoryCrafting.Container;

var changes: i32 = 0;
var stats: [16]i32 = undefined;
var stats_len: usize = 0;

fn onChanged(_: *Container, _: IInventory) void {
    changes += 1;
}

fn onStat(_: *Player, stat: ?*StatBase, count: i32) void {
    stats[stats_len..][0..2].* = .{ if (stat) |s| s.stat_id else -1, count };
    stats_len += 2;
}

fn triple(stack: ?*const ItemStack) [3]i32 {
    const s = stack orelse return .{ 0, 0, 0 };
    return .{ s.item_id, s.stack_size, s.getItemDamage() };
}

fn expectInts(r: *const fixture.Record, i: usize, actual: []const i32) !void {
    var buf: [256]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[i], &buf), actual);
}

fn expectState(r: *const fixture.Record, i: usize, inv: *const [6]IInventory) !void {
    var state: [19 * 3 + 1]i32 = undefined;
    var k: usize = 0;
    for (inv[0..4]) |v| {
        var s: i32 = 0;
        while (s < v.getSizeInventory()) : (s += 1) {
            state[k..][0..3].* = triple(v.getStackInSlot(s));
            k += 3;
        }
    }
    state[k] = changes;
    try expectInts(r, i, &state);
}

const Slots = union {
    plain: Slot,
    armor: mc.SlotArmor,
    crafting: mc.SlotCrafting,
    furnace: mc.SlotFurnace,

    fn make(self: *Slots, player: *Player, inv: *const [6]IInventory, i: i32, s: i32, kind: i32, armor_type: i32, matrix: i32) *Slot {
        const target = inv[@intCast(i)];
        switch (kind) {
            1 => {
                self.* = .{ .armor = .init(null, target, s, 8, -9, armor_type) };
                return &self.armor.base;
            },
            2 => {
                self.* = .{ .crafting = .init(player, inv[@intCast(matrix)], target, s, 8, -9) };
                return &self.crafting.base;
            },
            3 => {
                self.* = .{ .furnace = .init(player, target, s, 8, -9) };
                return &self.furnace.base;
            },
            else => {
                self.* = .{ .plain = .init(target, s, 8, -9) };
                return &self.plain;
            },
        }
    }
};

test "slots and inventories behave like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    const a = arena.allocator();

    const saved_items = Item.itemsList;
    defer {
        Item.itemsList = saved_items;
        StatList.field_25158_z = @splat(null);
        AchievementList.reset();
    }
    Item.itemsList = @splat(null);
    StatList.field_25158_z = @splat(null);

    var world: mc.World = .{ .rand = .init(0), .gpa = a };
    var player: Player = .{ .stat_hook = onStat };
    oop.cast(mc.Entity, &player).world_obj = &world;
    oop.cast(mc.Entity, &player).gpa = a;
    var container: Container = .{ .on_craft_matrix_changed = onChanged };
    var inv: [6]IInventory = undefined;
    var crafting: *mc.InventoryCrafting = undefined;
    var result: mc.InventoryCraftResult = undefined;
    var large: mc.InventoryLargeChest = undefined;
    var larger: mc.InventoryLargeChest = undefined;
    var slots: Slots = undefined;

    var it = fixture.iter(@embedFile("fixtures/Slot.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("item")) {
            const id = r.arg(i32, 0);
            const armor_type = r.arg(i32, 2);
            if (armor_type >= 0) {
                const armor = try a.create(mc.ItemArmor);
                armor.init(id - 256, 0, 0, armor_type);
            } else {
                const item = try a.create(Item);
                item.init(.plain, id - 256);
            }
            const container_id = r.arg(i32, 1);
            if (container_id >= 0) Item.itemsList[@intCast(id)].?.container_item = Item.itemsList[@intCast(container_id)].?;
            if (r.arg(i32, 3) >= 0) {
                const stat = try a.create(StatBase);
                stat.* = .init(.basic, r.arg(i32, 3), "crafted");
                StatList.field_25158_z[@intCast(id)] = stat;
            }
        } else if (r.is("achievements")) {
            const vars = [_]*?*mc.Achievement{ &AchievementList.buildWorkBench, &AchievementList.buildPickaxe, &AchievementList.buildFurnace, &AchievementList.buildHoe, &AchievementList.makeBread, &AchievementList.bakeCake, &AchievementList.buildBetterPickaxe, &AchievementList.buildSword, &AchievementList.acquireIron, &AchievementList.cookFish };
            for (vars, 0..) |v, i| {
                // Only the id of the stat is read.
                const achievement = try a.create(mc.Achievement);
                achievement.base = .init(.achievement, r.arg(i32, i), "achievement");
                v.* = achievement;
            }
        } else if (r.is("reset")) {
            changes = 0;
            const basic = try mc.InventoryBasic.init(a, "Basic", 5);
            crafting = try mc.InventoryCrafting.init(a, &container, 3, 3);
            result = .init();
            const other = try mc.InventoryBasic.init(a, "Other", 4);
            inv[0] = .from(mc.InventoryBasic, basic);
            inv[1] = .from(mc.InventoryCrafting, crafting);
            inv[2] = .from(mc.InventoryCraftResult, &result);
            inv[3] = .from(mc.InventoryBasic, other);
            large = .init("Large chest", inv[0], inv[3]);
            inv[4] = .from(mc.InventoryLargeChest, &large);
            larger = .init("Larger chest", inv[4], inv[1]);
            inv[5] = .from(mc.InventoryLargeChest, &larger);
        } else if (r.is("set") or r.is("put")) {
            const i = r.arg(i32, 0);
            const s = r.arg(i32, 1);
            var stack: ?*ItemStack = null;
            if (r.arg(i32, 2) != 0) {
                stack = try a.create(ItemStack);
                stack.?.* = .init(r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4));
            }
            if (r.is("put")) {
                slots.make(&player, &inv, i, s, r.arg(i32, 5), r.arg(i32, 6), r.arg(i32, 7)).putStack(stack);
            } else {
                inv[@intCast(i)].setInventorySlotContents(s, stack);
            }
            try expectState(r, 0, &inv);
        } else if (r.is("decr")) {
            const got = inv[@intCast(r.arg(i32, 0))].decrStackSize(r.arg(i32, 1), r.arg(i32, 2));
            try expectInts(r, 0, &triple(got));
            try expectState(r, 1, &inv);
        } else if (r.is("slotDecr")) {
            const slot = slots.make(&player, &inv, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5));
            try expectInts(r, 0, &triple(slot.decrStackSize(r.arg(i32, 2))));
            try expectState(r, 1, &inv);
        } else if (r.is("get")) {
            try expectInts(r, 0, &triple(inv[@intCast(r.arg(i32, 0))].getStackInSlot(r.arg(i32, 1))));
            try expectInts(r, 1, &triple(crafting.func_21103_b(r.arg(i32, 2), r.arg(i32, 3))));
        } else if (r.is("info")) {
            const v = inv[@intCast(r.arg(i32, 0))];
            v.onInventoryChanged();
            try r.expect(i32, 0, v.getSizeInventory());
            try r.expect(i32, 1, v.getInventoryStackLimit());
            try r.expect([]const u8, 2, v.getInvName());
            try r.expect(bool, 3, v.canInteractWith(&player));
        } else if (r.is("slotInfo")) {
            const slot = slots.make(&player, &inv, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4));
            slot.onSlotChanged();
            try std.testing.expect(slot.isHere(inv[@intCast(r.arg(i32, 0))], r.arg(i32, 1)));
            try r.expect(bool, 0, slot.getHasStack());
            try expectInts(r, 1, &triple(slot.getStack()));
            try r.expect(i32, 2, oop.virtual(Slot, "getSlotStackLimit", slot, .{}));
            try r.expect(i32, 3, slot.getBackgroundIconIndex());
            try r.expect(i32, 4, slot.x_display_position);
            try r.expect(i32, 5, slot.y_display_position);
            try r.expect(i32, 6, slot.slot_number);
        } else if (r.is("valid")) {
            const slot = slots.make(&player, &inv, 0, 0, r.arg(i32, 0), r.arg(i32, 1), 1);
            var stack: ItemStack = .init(r.arg(i32, 2), 1, 0);
            try r.expect(bool, 0, oop.virtual(Slot, "isItemValid", slot, .{&stack}));
        } else if (r.is("pickup")) {
            const slot = slots.make(&player, &inv, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 5), r.arg(i32, 6), r.arg(i32, 7));
            var stack: ItemStack = .init(r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4));
            stats_len = 0;
            oop.virtual(Slot, "onPickupFromSlot", slot, .{&stack});
            try expectInts(r, 0, stats[0..stats_len]);
            try expectState(r, 1, &inv);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
