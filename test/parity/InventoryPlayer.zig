const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Entity = mc.Entity;
const Inventory = mc.InventoryPlayer;
const Item = mc.Item;
const ItemStack = mc.ItemStack;
const Player = mc.EntityPlayer;

var plain: [7]Item = undefined;
var armors: [8]mc.ItemArmor = undefined;
var swords: [5]mc.ItemSword = undefined;
var pickaxes: [5]mc.ItemPickaxe = undefined;

var dropped: [256]i32 = undefined;
var dropped_len: usize = 0;
var changed: i32 = 0;
var stats: i32 = 0;

fn onDrop(_: *Player, stack: *ItemStack, random: bool) void {
    for ([_]i32{ stack.item_id, stack.stack_size, stack.getItemDamage(), @intFromBool(random) }) |v| {
        dropped[dropped_len] = v;
        dropped_len += 1;
    }
}

fn onChanged(_: *Player, stack: ?*ItemStack) void {
    changed = if (stack) |s| s.item_id else -1;
}

fn onStat(_: *Player, _: ?*mc.StatBase, _: i32) void {
    stats += 1;
}

fn triple(stack: ?*const ItemStack) [3]i32 {
    const s = stack orelse return .{ 0, 0, 0 };
    return .{ s.item_id, s.stack_size, s.getItemDamage() };
}

fn expectInts(r: *const fixture.Record, i: usize, actual: []const i32) !void {
    var buf: [256]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[i], &buf), actual);
}

fn expectState(r: *const fixture.Record, i: usize, inv: *Inventory) !void {
    var state: [162]i32 = @splat(0);
    for (0..40) |slot| {
        if (inv.getStackInSlot(@intCast(slot))) |s| {
            state[slot * 4 ..][0..4].* = .{ s.item_id, s.stack_size, s.getItemDamage(), s.animations_to_go };
        }
    }
    state[160] = inv.current_item;
    state[161] = @intFromBool(inv.inventory_changed);
    try expectInts(r, i, &state);
}

test "the player inventory behaves like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    const a = arena.allocator();

    mc.Material.clinit();
    mc.Block.blocksList = @splat(null);
    mc.Blocks.clinit();
    const saved_items = Item.itemsList;
    defer Item.itemsList = saved_items;
    Item.itemsList = @splat(null);

    var world: mc.World = .{ .rand = .init(0), .gpa = a };
    var player: Player = undefined;
    var other: Player = .{};
    var cursor: ItemStack = undefined;

    var counts: [4]usize = @splat(0);
    var it = fixture.iter(@embedFile("fixtures/InventoryPlayer.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        const inv = &player.inventory;
        if (r.is("item")) {
            const item = &plain[counts[0]];
            item.init(.plain, r.arg(i32, 0));
            _ = item.setMaxStackSize(r.arg(i32, 1)).setMaxDamage(r.arg(i32, 2)).setHasSubtypes(r.arg(bool, 3));
            counts[0] += 1;
        } else if (r.is("armor")) {
            const item = &armors[counts[1]];
            item.init(r.arg(i32, 0), r.arg(i32, 1), 0, r.arg(i32, 2));
            counts[1] += 1;
        } else if (r.is("sword")) {
            const item = &swords[counts[2]];
            item.init(r.arg(i32, 0), mc.EnumToolMaterial.values()[@intCast(r.arg(i32, 1))]);
            counts[2] += 1;
        } else if (r.is("pickaxe")) {
            const item = &pickaxes[counts[3]];
            item.init(r.arg(i32, 0), mc.EnumToolMaterial.values()[@intCast(r.arg(i32, 1))]);
            counts[3] += 1;
        } else if (r.is("reset")) {
            player = .{ .drop_hook = onDrop, .item_changed_hook = onChanged, .stat_hook = onStat, .inventory = .init() };
            const entity = oop.cast(Entity, &player);
            entity.gpa = a;
            entity.world_obj = &world;
        } else if (r.is("add")) {
            var s: ItemStack = .init(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
            try r.expect(bool, 0, inv.addItemStackToInventory(&s));
            try r.expect(i32, 1, s.stack_size);
            try expectState(r, 2, inv);
        } else if (r.is("set")) {
            var stack: ?*ItemStack = null;
            if (r.arg(i32, 1) != 0) {
                stack = try a.create(ItemStack);
                stack.?.* = .init(r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3));
            }
            inv.setInventorySlotContents(r.arg(i32, 0), stack);
            try expectState(r, 0, inv);
        } else if (r.is("decr")) {
            const s = inv.decrStackSize(r.arg(i32, 0), r.arg(i32, 1));
            try r.expect(bool, 0, s != null);
            try expectInts(r, 1, &triple(s));
            try expectState(r, 2, inv);
        } else if (r.is("get")) {
            try expectInts(r, 0, &triple(inv.getStackInSlot(r.arg(i32, 0))));
            try expectInts(r, 1, &triple(inv.getCurrentItem()));
        } else if (r.is("current")) {
            inv.current_item = r.arg(i32, 0);
            try expectInts(r, 0, &triple(inv.getCurrentItem()));
        } else if (r.is("setCurrentItem")) {
            inv.setCurrentItem(r.arg(i32, 0), false);
            try expectState(r, 0, inv);
        } else if (r.is("change")) {
            inv.changeCurrentItem(r.arg(i32, 0));
            try r.expect(i32, 0, inv.current_item);
        } else if (r.is("consume")) {
            try r.expect(bool, 0, inv.consumeInventoryItem(r.arg(i32, 0)));
            try expectState(r, 1, inv);
        } else if (r.is("animate")) {
            inv.decrementAnimations();
            try expectState(r, 0, inv);
        } else if (r.is("damageArmor")) {
            stats = 0;
            inv.damageArmor(r.arg(i32, 0));
            try r.expect(i32, 0, stats);
            try expectState(r, 1, inv);
        } else if (r.is("armorValue")) {
            try r.expect(i32, 0, inv.getTotalArmorValue());
        } else if (r.is("armorItem")) {
            try expectInts(r, 0, &triple(inv.armorItemInSlot(r.arg(i32, 0))));
        } else if (r.is("block")) {
            // Java wraps the current item before asking.
            inv.current_item = @mod(inv.current_item, 9);
            const block = mc.Block.blocksList[@intCast(r.arg(i32, 0))].?;
            try r.expect(f32, 0, inv.getStrVsBlock(block));
            try r.expect(bool, 1, inv.canHarvestBlock(block));
            try r.expect(i32, 2, inv.getDamageVsEntity(oop.cast(Entity, &player)));
        } else if (r.is("drop")) {
            dropped_len = 0;
            inv.dropAllItems();
            try expectInts(r, 0, dropped[0..dropped_len]);
            try expectState(r, 1, inv);
        } else if (r.is("cursor")) {
            inv.onInventoryChanged();
            var stack: ?*ItemStack = null;
            if (r.arg(i32, 0) != 0) {
                cursor = .init(r.arg(i32, 0), 3, 1);
                stack = &cursor;
            }
            changed = 0;
            inv.setItemStack(stack);
            try r.expect(i32, 0, changed);
            try expectInts(r, 1, &triple(inv.getItemStack()));
            try expectState(r, 2, inv);
        } else if (r.is("canInteract")) {
            const mine = oop.cast(Entity, &player);
            mine.is_dead = r.arg(bool, 0);
            const theirs = oop.cast(Entity, &other);
            theirs.pos_x = r.arg(f64, 1);
            theirs.pos_y = r.arg(f64, 2);
            theirs.pos_z = r.arg(f64, 3);
            try r.expect(bool, 0, inv.canInteractWith(&other));
            mine.is_dead = false;
        } else if (r.is("has")) {
            const s: ItemStack = .init(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
            try r.expect(bool, 0, inv.func_28018_c(&s));
            try r.expect(i32, 1, inv.getSizeInventory());
            try r.expect(i32, 2, inv.getInventoryStackLimit());
            try r.expect([]const u8, 3, inv.getInvName());
        } else if (r.is("write")) {
            const list = try mc.NBTTagList.init(a);
            var buf: [160]i32 = undefined;
            const written = inv.writeToNBT(list);
            var i: i32 = 0;
            while (i < written.tagCount()) : (i += 1) {
                const tag = oop.cast(mc.NBTTagCompound, written.tagAt(i));
                buf[@intCast(i * 4)..][0..4].* = .{ tag.getByte("Slot"), tag.getShort("id"), tag.getByte("Count"), tag.getShort("Damage") };
            }
            try expectInts(r, 0, buf[0..@intCast(i * 4)]);
        } else if (r.is("read")) {
            var buf: [64]i32 = undefined;
            const in = fixture.parseArray(i32, r.args[0], &buf);
            const list = try mc.NBTTagList.init(a);
            var i: usize = 0;
            while (i < in.len) : (i += 4) {
                const tag = try mc.NBTTagCompound.init(a);
                try tag.setByte("Slot", @truncate(in[i]));
                try tag.setShort("id", @truncate(in[i + 1]));
                try tag.setByte("Count", @truncate(in[i + 2]));
                try tag.setShort("Damage", @truncate(in[i + 3]));
                try list.setTag(&tag.base);
            }
            inv.readFromNBT(list);
            try expectState(r, 0, inv);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
