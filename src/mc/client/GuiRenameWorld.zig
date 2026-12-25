const std = @import("std");

const java = @import("java");

const StringTranslate = @import("../misc/StringTranslate.zig");
const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");
const GuiTextField = @import("GuiTextField.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;
const oop = java.oop;

const GuiRenameWorld = @This();

pub const Base = GuiScreen;

// What String.trim strips: every char up to the space.
const trimmed_chars = blk: {
    var chars: [33]u8 = undefined;
    for (&chars, 0..) |*c, i| c.* = i;
    break :blk chars;
};

base: GuiScreen,
field_22112_a: *GuiScreen,
field_22114_h: ?GuiTextField = null,
// Borrowed from the caller.
field_22113_i: []const u8,
buttons: [2]GuiButton = undefined,

/// java: GuiRenameWorld.<init>(LGuiScreen;Ljava/lang/String;)V
pub fn init(parent: *GuiScreen, folder: []const u8) GuiRenameWorld {
    var base: GuiScreen = .init();
    base.base.kind = .rename_world;
    return .{ .base = base, .field_22112_a = parent, .field_22113_i = folder };
}

pub fn deinit(self: *GuiRenameWorld, gpa: std.mem.Allocator) void {
    if (self.field_22114_h) |*field| field.deinit();
    self.base.deinit(gpa);
}

/// java: GuiRenameWorld.updateScreen()V
pub fn updateScreen(self: *GuiRenameWorld) anyerror!void {
    self.field_22114_h.?.updateCursorCounter();
}

/// java: GuiRenameWorld.initGui()V
pub fn initGui(self: *GuiRenameWorld) anyerror!void {
    const mc = self.base.mc;
    const translate = StringTranslate.getInstance();
    Minecraft.lwjgl.enableRepeatEvents(true);
    self.base.control_list.clearRetainingCapacity();
    const x = int.idiv(self.base.width, 2) -% 100;
    const quarter = int.idiv(self.base.height, 4);
    self.buttons[0] = .init(0, x, quarter +% 96 +% 12, translate.translateKey("selectWorld.renameButton"));
    try self.base.control_list.append(mc.gpa, &self.buttons[0]);
    self.buttons[1] = .init(1, x, quarter +% 120 +% 12, translate.translateKey("gui.cancel"));
    try self.base.control_list.append(mc.gpa, &self.buttons[1]);
    const format = mc.getSaveLoader().?;
    var info = (try format.getWorldInfo(self.field_22113_i)) orelse return error.NullPointer;
    defer info.deinit();
    var field = try GuiTextField.init(mc.gpa, &self.base, self.base.font_renderer, x, 60, 200, 20, info.getWorldName());
    field.is_focused = true;
    field.setMaxStringLength(32);
    if (self.field_22114_h) |*old| old.deinit();
    self.field_22114_h = field;
}

/// java: GuiRenameWorld.onGuiClosed()V
pub fn onGuiClosed(_: *GuiRenameWorld) anyerror!void {
    Minecraft.lwjgl.enableRepeatEvents(false);
}

/// java: GuiRenameWorld.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiRenameWorld, button: *GuiButton) anyerror!void {
    const mc = self.base.mc;
    if (button.enabled) {
        if (button.id == 1) {
            try mc.displayGuiScreen(self.field_22112_a);
        } else if (button.id == 0) {
            const format = mc.getSaveLoader().?;
            const text = try self.field_22114_h.?.getText(mc.gpa);
            defer mc.gpa.free(text);
            try format.renameWorld(self.field_22113_i, std.mem.trim(u8, text, &trimmed_chars));
            try mc.displayGuiScreen(self.field_22112_a);
        }
    }
}

/// java: GuiRenameWorld.keyTyped(CI)V
pub fn keyTyped(self: *GuiRenameWorld, char: u16, key: i32) anyerror!void {
    const gpa = self.base.mc.gpa;
    try self.field_22114_h.?.textboxKeyTyped(char, key);
    const text = try self.field_22114_h.?.getText(gpa);
    defer gpa.free(text);
    self.base.control_list.items[0].enabled = std.mem.trim(u8, text, &trimmed_chars).len > 0;
    if (char == 13) {
        try oop.virtual(GuiScreen, "actionPerformed", &self.base, .{self.base.control_list.items[0]});
    }
}

/// java: GuiRenameWorld.mouseClicked(III)V
pub fn mouseClicked(self: *GuiRenameWorld, x: i32, y: i32, button: i32) anyerror!void {
    try oop.super(GuiRenameWorld, "mouseClicked", self, .{ x, y, button });
    self.field_22114_h.?.mouseClicked(x, y, button);
}

/// java: GuiRenameWorld.drawScreen(IIF)V
pub fn drawScreen(self: *GuiRenameWorld, mouse_x: i32, mouse_y: i32, partial: f32) anyerror!void {
    const translate = StringTranslate.getInstance();
    self.base.drawDefaultBackground();
    const half = int.idiv(self.base.width, 2);
    self.base.base.drawCenteredString(self.base.font_renderer, translate.translateKey("selectWorld.renameTitle"), half, int.idiv(self.base.height, 4) -% 60 +% 20, 16777215);
    self.base.base.drawString(self.base.font_renderer, translate.translateKey("selectWorld.enterName"), half -% 100, 47, 10526880);
    try self.field_22114_h.?.drawTextBox();
    try oop.super(GuiRenameWorld, "drawScreen", self, .{ mouse_x, mouse_y, partial });
}
