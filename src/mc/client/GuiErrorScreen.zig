const std = @import("std");

const java = @import("java");

const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");

const int = java.int;
const oop = java.oop;

const GuiErrorScreen = @This();

pub const Base = GuiScreen;

base: GuiScreen,
field_28098_a: i32 = 0,

/// java: GuiErrorScreen.<init>()V
pub fn init() GuiErrorScreen {
    var base: GuiScreen = .init();
    base.base.kind = .error_screen;
    return .{ .base = base };
}

pub fn deinit(self: *GuiErrorScreen, gpa: std.mem.Allocator) void {
    self.base.deinit(gpa);
}

/// java: GuiErrorScreen.updateScreen()V
pub fn updateScreen(self: *GuiErrorScreen) anyerror!void {
    self.field_28098_a +%= 1;
}

/// java: GuiErrorScreen.initGui()V
pub fn initGui(_: *GuiErrorScreen) anyerror!void {}

/// java: GuiErrorScreen.actionPerformed(LGuiButton;)V
pub fn actionPerformed(_: *GuiErrorScreen, _: *GuiButton) anyerror!void {}

/// java: GuiErrorScreen.keyTyped(CI)V
pub fn keyTyped(_: *GuiErrorScreen, _: u16, _: i32) anyerror!void {}

/// java: GuiErrorScreen.drawScreen(IIF)V
pub fn drawScreen(self: *GuiErrorScreen, mouse_x: i32, mouse_y: i32, partial: f32) anyerror!void {
    self.base.drawDefaultBackground();
    const gui = &self.base.base;
    const font = self.base.font_renderer;
    const left = int.idiv(self.base.width, 2) -% 140;
    const top = int.idiv(self.base.height, 4) -% 60;
    gui.drawCenteredString(font, "Out of memory!", int.idiv(self.base.width, 2), top +% 20, 16777215);
    gui.drawString(font, "Minecraft has run out of memory.", left, top +% 60 +% 0, 10526880);
    gui.drawString(font, "This could be caused by a bug in the game or by the", left, top +% 60 +% 18, 10526880);
    gui.drawString(font, "Java Virtual Machine not being allocated enough", left, top +% 60 +% 27, 10526880);
    gui.drawString(font, "memory. If you are playing in a web browser, try", left, top +% 60 +% 36, 10526880);
    gui.drawString(font, "downloading the game and playing it offline.", left, top +% 60 +% 45, 10526880);
    gui.drawString(font, "To prevent level corruption, the current game has quit.", left, top +% 60 +% 63, 10526880);
    gui.drawString(font, "Please restart the game.", left, top +% 60 +% 81, 10526880);
    try oop.super(GuiErrorScreen, "drawScreen", self, .{ mouse_x, mouse_y, partial });
}
