const std = @import("std");

const java = @import("java");

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");

const int = java.int;
const oop = java.oop;

const GuiGameOver = @This();

pub const Base = GuiScreen;

// TODO(port: GL11)
const GL11 = struct {
    fn glPushMatrix() void {
        @panic("TODO(port: GL11)");
    }
    fn glPopMatrix() void {
        @panic("TODO(port: GL11)");
    }
    fn glScalef(_: f32, _: f32, _: f32) void {
        @panic("TODO(port: GL11)");
    }
};

base: GuiScreen,
buttons: [2]GuiButton = undefined,

/// java: GuiGameOver.<init>()V
pub fn init() GuiGameOver {
    var base: GuiScreen = .init();
    base.base.kind = .game_over;
    return .{ .base = base };
}

pub fn deinit(self: *GuiGameOver, gpa: std.mem.Allocator) void {
    self.base.deinit(gpa);
}

/// java: GuiGameOver.initGui()V
pub fn initGui(self: *GuiGameOver) anyerror!void {
    const gpa = self.base.mc.gpa;
    self.base.control_list.clearRetainingCapacity();
    const x = int.idiv(self.base.width, 2) -% 100;
    const y = int.idiv(self.base.height, 4);
    self.buttons[0] = .init(1, x, y +% 72, "Respawn");
    try self.base.control_list.append(gpa, &self.buttons[0]);
    self.buttons[1] = .init(2, x, y +% 96, "Title menu");
    try self.base.control_list.append(gpa, &self.buttons[1]);
    if (self.base.mc.session == null) {
        self.base.control_list.items[1].enabled = false;
    }
}

/// java: GuiGameOver.keyTyped(CI)V
pub fn keyTyped(_: *GuiGameOver, _: u16, _: i32) anyerror!void {}

/// java: GuiGameOver.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiGameOver, var1: *GuiButton) anyerror!void {
    const mc = self.base.mc;
    if (var1.id == 1) {
        oop.virtual(EntityPlayer, "respawnPlayer", mc.the_player.?, .{});
        try mc.displayGuiScreen(null);
    }

    if (var1.id == 2) {
        try mc.changeWorld1(null);
        try mc.displayGuiScreen(mc.newMainMenu());
    }
}

/// java: GuiGameOver.drawScreen(IIF)V
pub fn drawScreen(self: *GuiGameOver, var1: i32, var2: i32, var3: f32) anyerror!void {
    const gui = &self.base.base;
    gui.drawGradientRect(0, 0, self.base.width, self.base.height, 1615855616, -1602211792);
    GL11.glPushMatrix();
    GL11.glScalef(2.0, 2.0, 2.0);
    gui.drawCenteredString(self.base.font_renderer, "Game over!", int.idiv(int.idiv(self.base.width, 2), 2), 30, 16777215);
    GL11.glPopMatrix();
    var buf: [32]u8 = undefined;
    // "&e" is what b1.7.3 shows, not a colour code.
    const score = std.fmt.bufPrint(&buf, "Score: &e{d}", .{self.base.mc.the_player.?.getScore()}) catch unreachable;
    gui.drawCenteredString(self.base.font_renderer, score, int.idiv(self.base.width, 2), 100, 16777215);
    try oop.super(GuiGameOver, "drawScreen", self, .{ var1, var2, var3 });
}

/// java: GuiGameOver.doesGuiPauseGame()Z
pub fn doesGuiPauseGame(_: *GuiGameOver) bool {
    return false;
}
