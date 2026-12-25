const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Gui = mc.GuiAchievements;
const Minecraft = mc.Minecraft;
const StatList = mc.StatList;

var displays: i32 = 0;
var focuses: i32 = 0;
var button_down = false;

fn display(_: *Minecraft, _: ?*mc.GuiScreen) anyerror!void {
    displays += 1;
}

// setIngameFocus asks this first.
fn active() bool {
    focuses += 1;
    return false;
}

fn isButtonDown(button: i32) bool {
    return button == 0 and button_down;
}

fn expectState(r: *const fixture.Record, gui: *const Gui) !void {
    try r.expect(f64, 0, gui.field_27116_m);
    try r.expect(f64, 1, gui.field_27115_n);
    try r.expect(f64, 2, gui.field_27114_o);
    try r.expect(f64, 3, gui.field_27113_p);
    try r.expect(f64, 4, gui.field_27112_q);
    try r.expect(f64, 5, gui.field_27111_r);
    try r.expect(i32, 6, gui.field_27122_w);
}

test "the achievement map scrolls, and its button and keys act, as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    // Draws nothing here (no GL yet), but must compile.
    _ = &Gui.drawScreen;

    const saved_lwjgl = Minecraft.lwjgl;
    defer Minecraft.lwjgl = saved_lwjgl;
    Minecraft.lwjgl.isActive = &active;
    Minecraft.lwjgl.isButtonDown = &isButtonDown;

    StatList.reset();
    defer StatList.reset();

    var settings: mc.GameSettings = .initEmpty();
    var minecraft: Minecraft = .{ .gpa = gpa, .game_settings = &settings, .display_gui_screen_override = &display };
    // Only the drawing reads it.
    var writer: mc.StatFileWriter = undefined;

    var gui: Gui = .init(&writer);
    gui.base.mc = &minecraft;
    defer gui.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/GuiAchievements.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("bounds")) {
            try r.expect(i32, 0, Gui.field_27126_s);
            try r.expect(i32, 1, Gui.field_27125_t);
            try r.expect(i32, 2, Gui.field_27124_u);
            try r.expect(i32, 3, Gui.field_27123_v);
        } else if (r.is("new")) {
            try expectState(r, &gui);
        } else if (r.is("pause")) {
            try r.expect(bool, 0, gui.doesGuiPauseGame());
        } else if (r.is("initGui")) {
            gui.base.width = r.arg(i32, 0);
            gui.base.height = r.arg(i32, 1);
            try gui.initGui();
            try gui.initGui();
            try r.expect(i32, 0, @intCast(gui.base.control_list.items.len));
            const button = gui.base.control_list.items[0];
            try r.expect(i32, 1, button.id);
            try r.expect(i32, 2, button.x_position);
            try r.expect(i32, 3, button.y_position);
            try r.expect(i32, 4, button.width);
            try r.expect(i32, 5, button.height);
            try std.testing.expectEqualStrings(r.rets[6]["s:".len..], button.display_string);
        } else if (r.is("key")) {
            displays = 0;
            focuses = 0;
            try gui.keyTyped('x', r.arg(i32, 0));
            try r.expect(i32, 0, displays);
            try r.expect(i32, 1, focuses);
        } else if (r.is("action")) {
            displays = 0;
            focuses = 0;
            var button: mc.GuiButton = .init(r.arg(i32, 0), 0, 0, "");
            try gui.actionPerformed(&button);
            try r.expect(i32, 0, displays);
            try r.expect(i32, 1, focuses);
        } else if (r.is("screen")) {
            gui.deinit(gpa);
            gui = .init(&writer);
            gui.base.mc = &minecraft;
            gui.base.width = r.arg(i32, 0);
            gui.base.height = r.arg(i32, 1);
        } else if (r.is("update")) {
            try gui.updateScreen();
            try expectState(r, &gui);
        } else if (r.is("set")) {
            gui.field_27114_o = r.arg(f64, 0);
            gui.field_27113_p = r.arg(f64, 1);
            gui.field_27112_q = r.arg(f64, 2);
            gui.field_27111_r = r.arg(f64, 3);
        } else if (r.is("drag")) {
            button_down = r.arg(bool, 0);
            gui.dragMap(r.arg(i32, 1), r.arg(i32, 2));
            try expectState(r, &gui);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
