const std = @import("std");

const java = @import("java");

const StringTranslate = @import("../misc/StringTranslate.zig");
const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");

const int = java.int;
const oop = java.oop;

const GuiConnectFailed = @This();

pub const Base = GuiScreen;

base: GuiScreen,
// A key without a translation is borrowed from the caller.
error_message: []const u8,
error_detail: []const u8,
formatted: ?[]u8 = null,
button: GuiButton = undefined,

/// java: GuiConnectFailed.<init>(Ljava/lang/String;Ljava/lang/String;[Ljava/lang/Object;)V
pub fn init(gpa: std.mem.Allocator, key: []const u8, detail_key: []const u8, args: ?[]const java.Format.Arg) java.Format.Error!GuiConnectFailed {
    var base: GuiScreen = .init();
    base.base.kind = .connect_failed;
    const translate = StringTranslate.getInstance();
    var self: GuiConnectFailed = .{ .base = base, .error_message = translate.translateKey(key), .error_detail = "" };
    if (args) |values| {
        self.formatted = try translate.translateKeyFormat(gpa, detail_key, values);
        self.error_detail = self.formatted.?;
    } else {
        self.error_detail = translate.translateKey(detail_key);
    }
    return self;
}

pub fn deinit(self: *GuiConnectFailed, gpa: std.mem.Allocator) void {
    if (self.formatted) |text| gpa.free(text);
    self.base.deinit(gpa);
}

/// java: GuiConnectFailed.updateScreen()V
pub fn updateScreen(_: *GuiConnectFailed) anyerror!void {}

/// java: GuiConnectFailed.keyTyped(CI)V
pub fn keyTyped(_: *GuiConnectFailed, _: u16, _: i32) anyerror!void {}

/// java: GuiConnectFailed.initGui()V
pub fn initGui(self: *GuiConnectFailed) anyerror!void {
    const translate = StringTranslate.getInstance();
    self.base.control_list.clearRetainingCapacity();
    self.button = .init(0, int.idiv(self.base.width, 2) -% 100, int.idiv(self.base.height, 4) +% 120 +% 12, translate.translateKey("gui.toMenu"));
    try self.base.control_list.append(self.base.mc.gpa, &self.button);
}

/// java: GuiConnectFailed.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiConnectFailed, button: *GuiButton) anyerror!void {
    if (button.id == 0) {
        // TODO(port: client-7) GuiMainMenu
        try self.base.mc.displayGuiScreen(self.base.mc.newScreen(.main_menu));
    }
}

/// java: GuiConnectFailed.drawScreen(IIF)V
pub fn drawScreen(self: *GuiConnectFailed, mouse_x: i32, mouse_y: i32, partial: f32) anyerror!void {
    self.base.drawDefaultBackground();
    self.base.base.drawCenteredString(self.base.font_renderer, self.error_message, int.idiv(self.base.width, 2), int.idiv(self.base.height, 2) -% 50, 16777215);
    self.base.base.drawCenteredString(self.base.font_renderer, self.error_detail, int.idiv(self.base.width, 2), int.idiv(self.base.height, 2) -% 10, 16777215);
    try oop.super(GuiConnectFailed, "drawScreen", self, .{ mouse_x, mouse_y, partial });
}
