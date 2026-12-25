const std = @import("std");

const java = @import("java");

const StatCollector = @import("../misc/StatCollector.zig");
const StatList = @import("../stats/StatList.zig");
const MathHelper = @import("../util/MathHelper.zig");
const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");

const int = java.int;
const oop = java.oop;

const GuiIngameMenu = @This();

pub const Base = GuiScreen;

base: GuiScreen,
update_counter2: i32 = 0,
update_counter: i32 = 0,
buttons: [5]GuiButton = undefined,

/// java: GuiIngameMenu.<init>()V
pub fn init() GuiIngameMenu {
    var base: GuiScreen = .init();
    base.base.kind = .ingame_menu;
    return .{ .base = base };
}

pub fn deinit(self: *GuiIngameMenu, gpa: std.mem.Allocator) void {
    self.base.deinit(gpa);
}

/// java: GuiIngameMenu.initGui()V
pub fn initGui(self: *GuiIngameMenu) anyerror!void {
    const gpa = self.base.mc.gpa;
    const list = &self.base.control_list;
    self.update_counter2 = 0;
    list.clearRetainingCapacity();
    const var1: i32 = -16;
    const center = int.idiv(self.base.width, 2);
    const quarter = int.idiv(self.base.height, 4);
    self.buttons[0] = .init(1, center -% 100, quarter +% 120 +% var1, "Save and quit to title");
    try list.append(gpa, &self.buttons[0]);
    if (self.base.mc.isMultiplayerWorld()) {
        list.items[0].display_string = "Disconnect";
    }

    self.buttons[1] = .init(4, center -% 100, quarter +% 24 +% var1, "Back to game");
    try list.append(gpa, &self.buttons[1]);
    self.buttons[2] = .init(0, center -% 100, quarter +% 96 +% var1, "Options...");
    try list.append(gpa, &self.buttons[2]);
    self.buttons[3] = .initSized(5, center -% 100, quarter +% 48 +% var1, 98, 20, StatCollector.translateToLocal("gui.achievements"));
    try list.append(gpa, &self.buttons[3]);
    self.buttons[4] = .initSized(6, center +% 2, quarter +% 48 +% var1, 98, 20, StatCollector.translateToLocal("gui.stats"));
    try list.append(gpa, &self.buttons[4]);
}

/// java: GuiIngameMenu.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiIngameMenu, button: *GuiButton) anyerror!void {
    const mc = self.base.mc;
    if (button.id == 0) {
        try mc.displayGuiScreen(mc.newOptions(&self.base));
    }

    if (button.id == 1) {
        try mc.stat_file_writer.readStat(StatList.leaveGameStat.?, 1);
        if (mc.isMultiplayerWorld()) {
            mc.the_world.?.sendQuittingDisconnectingPacket();
        }

        try mc.changeWorld1(null);
        try mc.displayGuiScreen(mc.newMainMenu());
    }

    if (button.id == 4) {
        try mc.displayGuiScreen(null);
        try mc.setIngameFocus();
    }

    if (button.id == 5) {
        try mc.displayGuiScreen(mc.newAchievements());
    }

    if (button.id == 6) {
        try mc.displayGuiScreen(mc.newStats(&self.base));
    }
}

/// java: GuiIngameMenu.updateScreen()V
pub fn updateScreen(self: *GuiIngameMenu) anyerror!void {
    try oop.super(GuiIngameMenu, "updateScreen", self, .{});
    self.update_counter +%= 1;
}

/// java: GuiIngameMenu.drawScreen(IIF)V
pub fn drawScreen(self: *GuiIngameMenu, var1: i32, var2: i32, var3: f32) anyerror!void {
    self.base.drawDefaultBackground();
    const stage = self.update_counter2;
    self.update_counter2 +%= 1;
    const var4 = !try self.base.mc.the_world.?.func_650_a(stage);
    if (var4 or self.update_counter < 20) {
        var var5: f32 = (@as(f32, @floatFromInt(int.irem(self.update_counter, 10))) + var3) / 10.0;
        var5 = MathHelper.sin(var5 * @as(f32, std.math.pi) * 2.0) * 0.2 + 0.8;
        const var6 = int.f2i(255.0 * var5);
        self.base.base.drawString(self.base.font_renderer, "Saving level..", 8, self.base.height -% 16, int.ishl(var6, 16) | int.ishl(var6, 8) | var6);
    }

    self.base.base.drawCenteredString(self.base.font_renderer, "Game menu", int.idiv(self.base.width, 2), 40, 16777215);
    try oop.super(GuiIngameMenu, "drawScreen", self, .{ var1, var2, var3 });
}
