const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Screen = mc.GuiScreen;
const Container = mc.Container;

const gpa = std.testing.allocator;

var click_buf: [64]u8 = undefined;
var click: []const u8 = "-";
var closed_buf: [16]u8 = undefined;
var closed_window: []const u8 = "-";
var down: [2]bool = .{ false, false };

fn windowClick(window: i32, slot: i32, button: i32, shift: bool, _: *mc.EntityPlayer) void {
    click = std.fmt.bufPrint(&click_buf, "{d} {d} {d} {}", .{ window, slot, button, shift }) catch unreachable;
}

fn windowClose(window: i32, _: *mc.EntityPlayer) void {
    closed_window = std.fmt.bufPrint(&closed_buf, "{d}", .{window}) catch unreachable;
}

fn keyDown(key: i32) bool {
    return (key == 42 and down[0]) or (key == 54 and down[1]);
}

fn number(slot: ?*mc.Slot) i32 {
    return if (slot) |s| s.slot_number else -1;
}

test "the container screen finds and clicks slots as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    // This draws (no GL yet), but must compile.
    _ = &mc.GuiContainer.drawScreen;

    const old_down = mc.Minecraft.lwjgl.isKeyDown;
    defer mc.Minecraft.lwjgl.isKeyDown = old_down;
    mc.Minecraft.lwjgl.isKeyDown = &keyDown;

    var settings: mc.GameSettings = .initEmpty();
    settings.gpa = gpa;
    defer settings.deinit();
    var player: mc.EntityPlayer = .{};
    var game: mc.Minecraft = .{ .gpa = gpa, .game_settings = &settings, .the_player = &player };
    const hooks: mc.PlayerController.WindowOverride = .{ .click = &windowClick, .close = &windowClose };
    var controller: mc.PlayerController = .{ .mc = &game, .window_override = &hooks };
    game.player_controller = &controller;

    var slots: Container = .init(gpa);
    defer slots.deinit();
    // What closeScreen puts back.
    var own: Container = .init(gpa);
    defer own.deinit();
    var screen: mc.GuiContainer = .init(&slots);
    defer screen.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/GuiContainer.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("open")) {
            slots.deinit();
            slots = .init(gpa);
            slots.window_id = r.arg(i32, 0);
            screen.deinit(gpa);
            screen = .init(&slots);
            screen.base.mc = &game;
            screen.base.width = r.arg(i32, 1);
            screen.base.height = r.arg(i32, 2);
        } else if (r.is("slot")) {
            slots.addNewSlot(mc.Slot.init(undefined, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2)));
        } else if (r.is("init")) {
            player.crafting_inventory = null;
            player.inventory_slots = null;
            try oop.virtual(Screen, "initGui", &screen.base, .{});
            try r.expect(bool, 0, player.crafting_inventory == &slots);
            try r.expect(bool, 1, oop.virtual(Screen, "doesGuiPauseGame", &screen.base, .{}));
        } else if (r.is("over")) {
            const x = r.arg(i32, 0);
            const y = r.arg(i32, 1);
            try r.expect(bool, 0, screen.getIsMouseOverSlot(slots.slots.items[0], x, y));
            try r.expect(i32, 1, number(screen.getSlotAtPosition(x, y)));
        } else if (r.is("click")) {
            const x = r.arg(i32, 0);
            const y = r.arg(i32, 1);
            const button = r.arg(i32, 2);
            down = .{ r.arg(bool, 3), r.arg(bool, 4) };
            click = "-";
            try oop.virtual(Screen, "mouseClicked", &screen.base, .{ x, y, button });
            try oop.virtual(Screen, "mouseMovedOrUp", &screen.base, .{ x, y, button });
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), click);
        } else if (r.is("key")) {
            player.inventory_slots = &own;
            player.crafting_inventory = null;
            try oop.virtual(Screen, "keyTyped", &screen.base, .{ 'e', r.arg(i32, 0) });
            try r.expect(bool, 0, player.crafting_inventory == &own);
        } else if (r.is("update")) {
            player.base.health = r.arg(i32, 0);
            player.base.base.is_dead = r.arg(bool, 1);
            player.inventory_slots = &own;
            player.crafting_inventory = null;
            try oop.virtual(Screen, "updateScreen", &screen.base, .{});
            try r.expect(bool, 0, player.crafting_inventory == &own);
        } else if (r.is("close")) {
            closed_window = "-";
            try oop.virtual(Screen, "onGuiClosed", &screen.base, .{});
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), closed_window);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
