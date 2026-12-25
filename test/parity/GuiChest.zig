const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Screen = mc.GuiScreen;
const Inventory = mc.IInventory;

const gpa = std.testing.allocator;

var dropped_buf: [256]u8 = undefined;
var dropped: usize = 0;
var closed_buf: [16]u8 = undefined;
var closed_window: []const u8 = "-";

fn drop(_: *mc.EntityPlayer, stack: *mc.ItemStack, _: bool) void {
    const text = std.fmt.bufPrint(dropped_buf[dropped..], "{s}{d}x{d}", .{ if (dropped == 0) "" else " ", stack.item_id, stack.stack_size }) catch unreachable;
    dropped += text.len;
}

fn windowClose(window: i32, _: *mc.EntityPlayer) void {
    closed_window = std.fmt.bufPrint(&closed_buf, "{d}", .{window}) catch unreachable;
}

// The slots' places and the window's size, from the return value `first` on.
fn expectShape(r: *const fixture.Record, first: usize, screen: *const mc.GuiContainer) !void {
    try r.expect(i32, first, screen.x_size);
    try r.expect(i32, first + 1, screen.y_size);
    var buf: [256]i32 = undefined;
    const slots = screen.inventory_slots.slots.items;
    for (slots, 0..) |s, i| {
        buf[i * 2] = s.x_display_position;
        buf[i * 2 + 1] = s.y_display_position;
    }
    var expected: [256]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[first + 2], &expected), buf[0 .. slots.len * 2]);
}

test "the container screens are built and closed as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    const a = arena.allocator();

    // These draw (no GL yet), but must compile.
    _ = &mc.GuiChest.drawGuiContainerForegroundLayer;
    _ = &mc.GuiChest.drawGuiContainerBackgroundLayer;
    _ = &mc.GuiCrafting.drawGuiContainerForegroundLayer;
    _ = &mc.GuiCrafting.drawGuiContainerBackgroundLayer;
    _ = &mc.GuiDispenser.drawGuiContainerForegroundLayer;
    _ = &mc.GuiDispenser.drawGuiContainerBackgroundLayer;
    _ = &mc.GuiFurnace.drawGuiContainerForegroundLayer;
    _ = &mc.GuiFurnace.drawGuiContainerBackgroundLayer;

    mc.Material.clinit();
    const saved_blocks = mc.Block.blocksList;
    defer mc.Block.blocksList = saved_blocks;
    mc.Block.blocksList = @splat(null);
    mc.Blocks.clinit();
    const saved_items = mc.Item.itemsList;
    defer mc.Item.itemsList = saved_items;
    mc.Item.itemsList = @splat(null);
    mc.StatList.reset();
    defer mc.StatList.reset();
    mc.StatList.func_27360_a();

    var player: mc.EntityPlayer = .{};
    player.drop_hook = &drop;
    var game: mc.Minecraft = .{ .gpa = gpa, .the_player = &player };
    const hooks: mc.PlayerController.WindowOverride = .{ .click = undefined, .close = &windowClose };
    var controller: mc.PlayerController = .{ .mc = &game, .window_override = &hooks };
    game.player_controller = &controller;
    const own = Inventory.from(mc.InventoryPlayer, &player.inventory);

    var world: mc.World = undefined;
    var crafting: ?mc.GuiCrafting = null;
    defer if (crafting) |*s| s.deinit(gpa);
    var stacks: [10]mc.ItemStack = undefined;

    var it = fixture.iter(@embedFile("fixtures/GuiChest.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("chest")) {
            const k = r.arg(i32, 0);
            const lower = switch (k) {
                0 => Inventory.from(mc.TileEntityChest, try mc.TileEntityChest.init(a)),
                1 => Inventory.from(mc.TileEntityDispenser, try mc.TileEntityDispenser.init(a)),
                2 => Inventory.from(mc.TileEntityFurnace, try mc.TileEntityFurnace.init(a)),
                else => large: {
                    const first = Inventory.from(mc.TileEntityChest, try mc.TileEntityChest.init(a));
                    const second = Inventory.from(mc.TileEntityChest, try mc.TileEntityChest.init(a));
                    const both = try a.create(mc.InventoryLargeChest);
                    both.* = .init("Large chest", first, second);
                    break :large Inventory.from(mc.InventoryLargeChest, both);
                },
            };
            var screen = try mc.GuiChest.init(gpa, own, lower);
            defer screen.deinit(gpa);
            try r.expect(bool, 0, screen.base.base.field_948_f);
            try r.expect(i32, 1, screen.inventory_rows);
            try expectShape(r, 2, &screen.base);
        } else if (r.is("dispenser")) {
            var screen = try mc.GuiDispenser.init(gpa, &player.inventory, try mc.TileEntityDispenser.init(a));
            defer screen.deinit(gpa);
            try expectShape(r, 0, &screen.base);
        } else if (r.is("furnace")) {
            var screen = try mc.GuiFurnace.init(gpa, &player.inventory, try mc.TileEntityFurnace.init(a));
            defer screen.deinit(gpa);
            try expectShape(r, 0, &screen.base);
        } else if (r.is("crafting")) {
            if (crafting) |*s| s.deinit(gpa);
            crafting = null;
            world = .{ .rand = .init(0), .gpa = a, .multiplayer_world = r.arg(bool, 0) };
            crafting = try mc.GuiCrafting.init(gpa, &player.inventory, &world, 0, 64, 0);
            crafting.?.base.base.mc = &game;
            crafting.?.base.inventory_slots.window_id = r.arg(i32, 1);
            try expectShape(r, 0, &crafting.?.base);
        } else if (r.is("matrix")) {
            const i: usize = @intCast(r.arg(i32, 0));
            stacks[i] = .init(r.arg(i32, 1), r.arg(i32, 2), 0);
            const container = oop.cast(mc.ContainerWorkbench, crafting.?.base.inventory_slots);
            container.craft_matrix.stack_list[i] = &stacks[i];
        } else if (r.is("cursor")) {
            stacks[9] = .init(r.arg(i32, 0), r.arg(i32, 1), 0);
            player.inventory.setItemStack(&stacks[9]);
        } else if (r.is("close")) {
            dropped = 0;
            closed_window = "-";
            try oop.virtual(Screen, "onGuiClosed", &crafting.?.base.base, .{});
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), closed_window);
            try std.testing.expectEqualStrings(r.ret([]const u8, 1), if (dropped == 0) "-" else dropped_buf[0..dropped]);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
