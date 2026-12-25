const std = @import("std");

const java = @import("java");

const StringTranslate = @import("../misc/StringTranslate.zig");
const GameSettings = @import("GameSettings.zig");
const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");
const GuiSmallButton = @import("GuiSmallButton.zig");

const int = java.int;
const oop = java.oop;

const GuiControls = @This();

pub const Base = GuiScreen;

const binding_count = 10;

base: GuiScreen,
parent_screen: *GuiScreen,
screen_title: []const u8 = "Controls",
options: *GameSettings,
button_id: i32 = -1,
buttons: [binding_count]GuiSmallButton = undefined,
done: GuiButton = undefined,
// Only the button waiting for a key has a label of its own.
waiting_label: [64]u8 = undefined,

/// java: GuiControls.<init>(LGuiScreen;LGameSettings;)V
pub fn init(parent: *GuiScreen, options: *GameSettings) GuiControls {
    var base: GuiScreen = .init();
    base.base.kind = .controls;
    return .{ .base = base, .parent_screen = parent, .options = options };
}

pub fn deinit(self: *GuiControls, gpa: std.mem.Allocator) void {
    self.base.deinit(gpa);
}

/// java: GuiControls.func_20080_j()I
fn func_20080_j(self: *const GuiControls) i32 {
    return int.idiv(self.base.width, 2) -% 155;
}

fn displayString(self: *GuiControls, index: i32) []const u8 {
    return self.options.getOptionDisplayString(index) orelse "";
}

/// java: GuiControls.initGui()V
pub fn initGui(self: *GuiControls) anyerror!void {
    const gpa = self.base.mc.gpa;
    const translate = StringTranslate.getInstance();
    const left = self.func_20080_j();

    var i: i32 = 0;
    while (i < binding_count) : (i += 1) {
        const button = &self.buttons[@intCast(i)];
        button.* = .initSized(i, left +% int.irem(i, 2) *% 160, int.idiv(self.base.height, 6) +% 24 *% (i >> 1), 70, 20, self.displayString(i));
        try self.base.control_list.append(gpa, &button.base);
    }

    self.done = .init(200, int.idiv(self.base.width, 2) -% 100, int.idiv(self.base.height, 6) +% 168, translate.translateKey("gui.done"));
    try self.base.control_list.append(gpa, &self.done);
    self.screen_title = translate.translateKey("controls.title");
}

/// java: GuiControls.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiControls, button: *GuiButton) anyerror!void {
    var i: i32 = 0;
    while (i < binding_count) : (i += 1) {
        self.base.control_list.items[@intCast(i)].display_string = self.displayString(i);
    }

    if (button.id == 200) {
        try self.base.mc.displayGuiScreen(self.parent_screen);
    } else {
        self.button_id = button.id;
        const name = self.options.getOptionDisplayString(button.id) orelse "null";
        button.display_string = try std.fmt.bufPrint(&self.waiting_label, "> {s} <", .{name});
    }
}

/// java: GuiControls.keyTyped(CI)V
pub fn keyTyped(self: *GuiControls, char: u16, key: i32) anyerror!void {
    if (self.button_id >= 0) {
        self.options.setKeyBinding(self.button_id, key);
        self.base.control_list.items[@intCast(self.button_id)].display_string = self.displayString(self.button_id);
        self.button_id = -1;
    } else {
        try oop.super(GuiControls, "keyTyped", self, .{ char, key });
    }
}

/// java: GuiControls.drawScreen(IIF)V
pub fn drawScreen(self: *GuiControls, mouse_x: i32, mouse_y: i32, partial: f32) anyerror!void {
    self.base.drawDefaultBackground();
    self.base.base.drawCenteredString(self.base.font_renderer, self.screen_title, int.idiv(self.base.width, 2), 20, 16777215);
    const left = self.func_20080_j();

    var i: i32 = 0;
    while (i < binding_count) : (i += 1) {
        self.base.base.drawString(self.base.font_renderer, self.options.getKeyBindingDescription(i), left +% int.irem(i, 2) *% 160 +% 70 +% 6, int.idiv(self.base.height, 6) +% 24 *% (i >> 1) +% 7, -1);
    }

    try oop.super(GuiControls, "drawScreen", self, .{ mouse_x, mouse_y, partial });
}
