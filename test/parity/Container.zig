const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Container = mc.Container;
const Entity = mc.Entity;
const IInventory = mc.IInventory;
const Item = mc.Item;
const ItemStack = mc.ItemStack;
const Player = mc.EntityPlayer;

var drops: std.ArrayList([4]i32) = .empty;
var events: std.ArrayList(i32) = .empty;
var arena_allocator: std.mem.Allocator = undefined;

var world_block: i32 = 0;
var world_tile: ?*mc.TileEntity = null;

fn onDrop(_: *Player, stack: *ItemStack, random: bool) void {
    const row = .{ stack.item_id, stack.stack_size, stack.getItemDamage(), @intFromBool(random) };
    drops.append(arena_allocator, row) catch @panic("OOM");
}

fn onStat(_: *Player, _: ?*mc.StatBase, _: i32) void {}

fn getBlockId(_: *anyopaque, _: i32, _: i32, _: i32) i32 {
    return world_block;
}

fn getBlockTileEntity(_: *anyopaque, _: i32, _: i32, _: i32) ?*mc.TileEntity {
    return world_tile;
}

fn triple(stack: ?ItemStack) [3]i32 {
    const s = stack orelse return .{ 0, 0, 0 };
    return .{ s.item_id, s.stack_size, s.getItemDamage() };
}

fn value(stack: ?*ItemStack) ?ItemStack {
    return if (stack) |s| s.* else null;
}

fn newStack(id: i32, size: i32, damage: i32) !?*ItemStack {
    if (id == 0) return null;
    const stack = try arena_allocator.create(ItemStack);
    stack.* = .init(id, size, damage);
    return stack;
}

const Recorder = struct {
    pub fn updateCraftingInventory(_: *Recorder, _: *Container, _: []const ?*ItemStack) void {}

    pub fn updateCraftingInventorySlot(_: *Recorder, _: *Container, slot: i32, stack: ?*ItemStack) void {
        events.append(arena_allocator, slot) catch @panic("OOM");
        events.appendSlice(arena_allocator, &triple(value(stack))) catch @panic("OOM");
    }

    pub fn updateCraftingInventoryInfo(_: *Recorder, _: *Container, id: i32, v: i32) void {
        events.appendSlice(arena_allocator, &.{ -1, id, v }) catch @panic("OOM");
    }
};

fn expectInts(r: *const fixture.Record, i: usize, actual: []const i32) !void {
    var buf: [1024]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[i], &buf), actual);
}

fn expectEvents(r: *const fixture.Record, i: usize) !void {
    try expectInts(r, i, events.items);
    events.clearRetainingCapacity();
}

fn expectState(r: *const fixture.Record, i: usize, container: *Container, player: *Player) !void {
    var ints: std.ArrayList(i32) = .empty;
    for (container.slots.items) |slot| try ints.appendSlice(arena_allocator, &triple(value(slot.getStack())));
    try ints.appendSlice(arena_allocator, &triple(value(player.inventory.getItemStack())));
    try ints.append(arena_allocator, @intCast(drops.items.len));
    for (drops.items) |d| try ints.appendSlice(arena_allocator, &d);
    drops.clearRetainingCapacity();
    const bytes = try arena_allocator.alloc(u8, ints.items.len * 4);
    for (ints.items, 0..) |v, k| std.mem.writeInt(i32, bytes[k * 4 ..][0..4], v, .big);
    try r.expectHashBytes(i, bytes);
}

test "containers move stacks like b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    const a = arena.allocator();
    arena_allocator = a;
    drops = .empty;
    events = .empty;

    const saved_items = Item.itemsList;
    defer Item.itemsList = saved_items;
    Item.itemsList = @splat(null);

    var vtable: mc.World.Hooks.VTable = undefined;
    vtable.getBlockId = getBlockId;
    vtable.getBlockTileEntity = getBlockTileEntity;
    var hook_state: u8 = 0;

    var recorder: Recorder = .{};
    var world: mc.World = undefined;
    var player: *Player = undefined;
    var container: *Container = undefined;
    var furnace: ?*mc.TileEntityFurnace = null;
    var tile: ?*mc.TileEntity = null;
    var position: [3]i32 = undefined;

    var it = fixture.iter(@embedFile("fixtures/Container.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("item")) {
            const id = r.arg(i32, 0);
            const armor_type = r.arg(i32, 4);
            if (armor_type >= 0) {
                const armor = try a.create(mc.ItemArmor);
                armor.init(id - 256, 0, 0, armor_type);
            } else {
                const item = try a.create(Item);
                item.init(.plain, id - 256);
            }
            const item = Item.itemsList[@intCast(id)].?;
            item.max_stack_size = r.arg(i32, 1);
            item.has_subtypes = r.arg(bool, 2);
            item.max_damage = r.arg(i32, 3);
            // Container items have lower ids than what holds them, so they exist already.
            const holder = r.arg(i32, 5);
            if (holder >= 0) item.container_item = Item.itemsList[@intCast(holder)].?;
        } else if (r.is("new")) {
            const kind = r.arg(i32, 0);
            const variant = r.arg(i32, 1);
            const flag = r.arg(bool, 2);
            position = .{ r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5) };
            world = .{ .rand = .init(0), .gpa = a, .multiplayer_world = flag, .hooks = .{ .ptr = &hook_state, .vtable = &vtable } };
            player = try a.create(Player);
            player.* = .{ .drop_hook = onDrop, .stat_hook = onStat };
            oop.cast(Entity, player).world_obj = &world;
            oop.cast(Entity, player).gpa = a;
            events.clearRetainingCapacity();
            furnace = null;
            tile = null;
            const inventory = IInventory.from(mc.InventoryPlayer, &player.inventory);
            container = switch (kind) {
                0 => chest: {
                    var held: IInventory = .from(mc.InventoryBasic, try mc.InventoryBasic.init(a, "a", if (variant == 0) 9 else 27));
                    if (variant == 2) {
                        const large = try a.create(mc.InventoryLargeChest);
                        large.* = .init("c", held, .from(mc.InventoryBasic, try mc.InventoryBasic.init(a, "b", 27)));
                        held = .from(mc.InventoryLargeChest, large);
                    }
                    break :chest &(try mc.ContainerChest.init(a, inventory, held)).base;
                },
                1 => dispenser: {
                    const entity = try mc.TileEntityDispenser.init(a);
                    tile = &entity.base;
                    break :dispenser &(try mc.ContainerDispenser.init(a, inventory, entity)).base;
                },
                2 => smelter: {
                    furnace = try mc.TileEntityFurnace.init(a);
                    tile = &furnace.?.base;
                    break :smelter &(try mc.ContainerFurnace.init(a, &player.inventory, furnace.?)).base;
                },
                3 => own: {
                    const made = if (variant == 0)
                        try mc.ContainerPlayer.init(a, &player.inventory)
                    else
                        try mc.ContainerPlayer.initSinglePlayer(a, &player.inventory, !flag);
                    try r.expect(i32, 1, @intFromBool(made.is_single_player));
                    break :own &made.base;
                },
                else => &(try mc.ContainerWorkbench.init(a, &player.inventory, &world, position[0], position[1], position[2])).base,
            };
            try container.field_20121_g.append(a, .from(Recorder, &recorder));
            try r.expect(i32, 0, @intCast(container.slots.items.len));
            try expectState(r, 2, container, player);
        } else if (r.is("layout")) {
            const slot = container.getSlot(r.arg(i32, 0));
            try r.expect(i32, 0, slot.x_display_position);
            try r.expect(i32, 1, slot.y_display_position);
            try r.expect(i32, 2, slot.slot_number);
        } else if (r.is("put")) {
            container.putStackInSlot(r.arg(i32, 0), try newStack(r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3)));
            try expectState(r, 0, container, player);
            try expectEvents(r, 1);
        } else if (r.is("cursor")) {
            player.inventory.setItemStack(try newStack(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2)));
        } else if (r.is("click")) {
            const got = container.func_27280_a(r.arg(i32, 0), r.arg(i32, 1), r.arg(bool, 2), player);
            try expectInts(r, 0, &triple(got));
            try expectState(r, 1, container, player);
            try expectEvents(r, 2);
        } else if (r.is("transfer")) {
            const got = oop.virtual(Container, "getStackInSlot", container, .{r.arg(i32, 0)});
            try expectInts(r, 0, &triple(got));
            try expectState(r, 1, container, player);
            try expectEvents(r, 2);
        } else if (r.is("update")) {
            oop.virtual(Container, "updateCraftingResults", container, .{});
            try expectEvents(r, 0);
        } else if (r.is("furnace")) {
            furnace.?.furnace_cook_time = r.arg(i32, 0);
            furnace.?.furnace_burn_time = r.arg(i32, 1);
            furnace.?.current_item_burn_time = r.arg(i32, 2);
        } else if (r.is("progress")) {
            oop.virtual(Container, "func_20112_a", container, .{ r.arg(i32, 0), r.arg(i32, 1) });
            try r.expect(i32, 0, if (furnace) |f| f.furnace_cook_time else 0);
            try r.expect(i32, 1, if (furnace) |f| f.furnace_burn_time else 0);
            try r.expect(i32, 2, if (furnace) |f| f.current_item_burn_time else 0);
        } else if (r.is("matrix")) {
            // Only the base method reads nothing of the argument, as do both overrides.
            oop.virtual(Container, "onCraftMatrixChanged", container, .{IInventory.from(mc.InventoryPlayer, &player.inventory)});
            try expectState(r, 0, container, player);
            try expectEvents(r, 1);
        } else if (r.is("txid")) {
            const start: i16 = @intCast(r.arg(i32, 0));
            container.field_20917_a = start;
            container.func_20113_a(start);
            container.func_20110_b(start);
            try r.expect(i32, 0, container.func_20111_a(&player.inventory));
            try r.expect(i32, 1, container.func_20111_a(&player.inventory));
        } else if (r.is("usable")) {
            world_block = r.arg(i32, 0);
            world_tile = if (r.arg(bool, 1)) tile else null;
            const entity = oop.cast(Entity, player);
            entity.pos_x = r.arg(f64, 2);
            entity.pos_y = r.arg(f64, 3);
            entity.pos_z = r.arg(f64, 4);
            if (tile) |t| {
                t.world_obj = &world;
                t.x_coord = position[0];
                t.y_coord = position[1];
                t.z_coord = position[2];
            }
            try r.expect(bool, 0, oop.virtual(Container, "isUsableByPlayer", container, .{player}));
            if (tile) |t| t.world_obj = null;
        } else if (r.is("putAll")) {
            var buf: [15]i32 = undefined;
            const flat = fixture.parseArray(i32, r.args[0], &buf);
            var stacks: [5]?*ItemStack = @splat(null);
            for (0..flat.len / 3) |i| stacks[i] = try newStack(flat[i * 3], flat[i * 3 + 1], flat[i * 3 + 2]);
            container.putStacksInSlots(stacks[0 .. flat.len / 3]);
            try expectState(r, 0, container, player);
            try expectEvents(r, 1);
        } else if (r.is("close")) {
            oop.virtual(Container, "onCraftGuiClosed", container, .{player});
            try expectState(r, 0, container, player);
            try expectEvents(r, 1);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
