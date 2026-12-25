const std = @import("std");

const java = @import("java");

const StringTranslate = @import("../misc/StringTranslate.zig");
const NetClientHandler = @import("../net/NetClientHandler.zig");
const Packet0KeepAlive = @import("../net/Packet0KeepAlive.zig");
const GuiButton = @import("GuiButton.zig");
const GuiScreen = @import("GuiScreen.zig");

const int = java.int;
const oop = java.oop;

const GuiDownloadTerrain = @This();

pub const Base = GuiScreen;

base: GuiScreen,
net_handler: *NetClientHandler,
update_counter: i32 = 0,

/// java: GuiDownloadTerrain.<init>(LNetClientHandler;)V
pub fn init(net_handler: *NetClientHandler) GuiDownloadTerrain {
    var base: GuiScreen = .init();
    base.base.kind = .download_terrain;
    return .{ .base = base, .net_handler = net_handler };
}

pub fn deinit(self: *GuiDownloadTerrain, gpa: std.mem.Allocator) void {
    self.base.deinit(gpa);
}

/// java: GuiDownloadTerrain.keyTyped(CI)V
pub fn keyTyped(_: *GuiDownloadTerrain, _: u16, _: i32) anyerror!void {}

/// java: GuiDownloadTerrain.initGui()V
pub fn initGui(self: *GuiDownloadTerrain) anyerror!void {
    self.base.control_list.clearRetainingCapacity();
}

/// java: GuiDownloadTerrain.updateScreen()V
pub fn updateScreen(self: *GuiDownloadTerrain) anyerror!void {
    self.update_counter +%= 1;
    if (int.irem(self.update_counter, 20) == 0) {
        const packet = try Packet0KeepAlive.init(self.net_handler.gpa);
        self.net_handler.addToSendQueue(&packet.base);
    }

    try self.net_handler.processReadPackets();
}

/// java: GuiDownloadTerrain.actionPerformed(LGuiButton;)V
pub fn actionPerformed(_: *GuiDownloadTerrain, _: *GuiButton) anyerror!void {}

/// java: GuiDownloadTerrain.drawScreen(IIF)V
pub fn drawScreen(self: *GuiDownloadTerrain, mouse_x: i32, mouse_y: i32, partial: f32) anyerror!void {
    self.base.drawBackground(0);
    const translate = StringTranslate.getInstance();
    self.base.base.drawCenteredString(self.base.font_renderer, translate.translateKey("multiplayer.downloadingTerrain"), int.idiv(self.base.width, 2), int.idiv(self.base.height, 2) -% 50, 16777215);
    try oop.super(GuiDownloadTerrain, "drawScreen", self, .{ mouse_x, mouse_y, partial });
}
