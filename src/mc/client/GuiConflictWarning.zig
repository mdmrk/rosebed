const std = @import("std");

const java = @import("java");

const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");

const int = java.int;
const oop = java.oop;

const GuiConflictWarning = @This();

pub const Base = GuiScreen;

base: GuiScreen,
update_counter: i32 = 0,
button: GuiButton = undefined,

/// java: GuiConflictWarning.<init>()V
pub fn init() GuiConflictWarning {
    var base: GuiScreen = .init();
    base.base.kind = .conflict_warning;
    return .{ .base = base };
}

pub fn deinit(self: *GuiConflictWarning, gpa: std.mem.Allocator) void {
    self.base.deinit(gpa);
}

/// java: GuiConflictWarning.updateScreen()V
pub fn updateScreen(self: *GuiConflictWarning) anyerror!void {
    self.update_counter +%= 1;
}

/// java: GuiConflictWarning.initGui()V
pub fn initGui(self: *GuiConflictWarning) anyerror!void {
    self.base.control_list.clearRetainingCapacity();
    self.button = .init(0, int.idiv(self.base.width, 2) -% 100, int.idiv(self.base.height, 4) +% 120 +% 12, "Back to title screen");
    try self.base.control_list.append(self.base.mc.gpa, &self.button);
}

/// java: GuiConflictWarning.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiConflictWarning, button: *GuiButton) anyerror!void {
    if (button.enabled) {
        if (button.id == 0) {
            // TODO(port: client-7) GuiMainMenu
            try self.base.mc.displayGuiScreen(self.base.mc.newScreen(.main_menu));
        }
    }
}

/// java: GuiConflictWarning.drawScreen(IIF)V
pub fn drawScreen(self: *GuiConflictWarning, mouse_x: i32, mouse_y: i32, partial: f32) anyerror!void {
    self.base.drawDefaultBackground();
    const font = self.base.font_renderer;
    const half = int.idiv(self.base.width, 2);
    const top = int.idiv(self.base.height, 4) -% 60;
    self.base.base.drawCenteredString(font, "Level save conflict", half, top +% 20, 16777215);
    self.base.base.drawString(font, "Minecraft detected a conflict in the level save data.", half -% 140, top +% 60 +% 0, 10526880);
    self.base.base.drawString(font, "This could be caused by two copies of the game", half -% 140, top +% 60 +% 18, 10526880);
    self.base.base.drawString(font, "accessing the same level.", half -% 140, top +% 60 +% 27, 10526880);
    self.base.base.drawString(font, "To prevent level corruption, the current game has quit.", half -% 140, top +% 60 +% 45, 10526880);
    try oop.super(GuiConflictWarning, "drawScreen", self, .{ mouse_x, mouse_y, partial });
}
