const std = @import("std");

const java = @import("java");

const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");
const GuiSmallButton = @import("GuiSmallButton.zig");

const int = java.int;
const oop = java.oop;

const GuiYesNo = @This();

pub const Base = GuiScreen;

base: GuiScreen,
parent_screen: *GuiScreen,
// The strings are borrowed from the caller.
message1: []const u8,
message2: []const u8,
field_22106_k: []const u8,
field_22105_l: []const u8,
world_number: i32,
buttons: [2]GuiSmallButton = undefined,

/// java: GuiYesNo.<init>(LGuiScreen;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;I)V
pub fn init(parent: *GuiScreen, message1: []const u8, message2: []const u8, yes: []const u8, no: []const u8, world_number: i32) GuiYesNo {
    var base: GuiScreen = .init();
    base.base.kind = .yes_no;
    return .{ .base = base, .parent_screen = parent, .message1 = message1, .message2 = message2, .field_22106_k = yes, .field_22105_l = no, .world_number = world_number };
}

pub fn deinit(self: *GuiYesNo, gpa: std.mem.Allocator) void {
    self.base.deinit(gpa);
}

/// java: GuiYesNo.initGui()V
pub fn initGui(self: *GuiYesNo) anyerror!void {
    const gpa = self.base.mc.gpa;
    const half = int.idiv(self.base.width, 2);
    const y = int.idiv(self.base.height, 6) +% 96;
    self.buttons[0] = .init(0, half -% 155 +% 0, y, self.field_22106_k);
    try self.base.control_list.append(gpa, &self.buttons[0].base);
    self.buttons[1] = .init(1, half -% 155 +% 160, y, self.field_22105_l);
    try self.base.control_list.append(gpa, &self.buttons[1].base);
}

/// java: GuiYesNo.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiYesNo, button: *GuiButton) anyerror!void {
    try oop.virtual(GuiScreen, "deleteWorld", self.parent_screen, .{ button.id == 0, self.world_number });
}

/// java: GuiYesNo.drawScreen(IIF)V
pub fn drawScreen(self: *GuiYesNo, mouse_x: i32, mouse_y: i32, partial: f32) anyerror!void {
    self.base.drawDefaultBackground();
    const half = int.idiv(self.base.width, 2);
    self.base.base.drawCenteredString(self.base.font_renderer, self.message1, half, 70, 16777215);
    self.base.base.drawCenteredString(self.base.font_renderer, self.message2, half, 90, 16777215);
    try oop.super(GuiYesNo, "drawScreen", self, .{ mouse_x, mouse_y, partial });
}
