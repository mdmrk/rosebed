const std = @import("std");

const java = @import("java");

const EntityClientPlayerMP = @import("../entity/EntityClientPlayerMP.zig");
const EntityPlayerSP = @import("../entity/EntityPlayerSP.zig");
const StringTranslate = @import("../misc/StringTranslate.zig");
const Packet19EntityAction = @import("../net/Packet19EntityAction.zig");
const GuiButton = @import("GuiButton.zig");
const GuiChat = @import("GuiChat.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;
const oop = java.oop;

const GuiSleepMP = @This();

pub const Base = GuiChat;

base: GuiChat,
stop_button: GuiButton = undefined,

/// java: GuiSleepMP.<init>()V
pub fn init() GuiSleepMP {
    var base: GuiChat = .init();
    base.base.base.kind = .sleep_mp;
    return .{ .base = base };
}

pub fn deinit(self: *GuiSleepMP, gpa: std.mem.Allocator) void {
    self.base.deinit(gpa);
}

/// java: GuiSleepMP.initGui()V
pub fn initGui(self: *GuiSleepMP) anyerror!void {
    Minecraft.lwjgl.enableRepeatEvents(true);
    const translate = StringTranslate.getInstance();
    const screen = &self.base.base;
    self.stop_button = .init(1, int.idiv(screen.width, 2) -% 100, screen.height -% 40, translate.translateKey("multiplayer.stopSleeping"));
    try screen.control_list.append(screen.mc.gpa, &self.stop_button);
}

/// java: GuiSleepMP.onGuiClosed()V
pub fn onGuiClosed(_: *GuiSleepMP) anyerror!void {
    Minecraft.lwjgl.enableRepeatEvents(false);
}

/// java: GuiSleepMP.keyTyped(CI)V
pub fn keyTyped(self: *GuiSleepMP, char: u16, key: i32) anyerror!void {
    if (key == 1) {
        try self.func_22115_j();
    } else if (key == 28) {
        const mc = self.base.base.mc;
        var trimmed: []const u16 = self.base.message.items;
        while (trimmed.len > 0 and trimmed[0] <= ' ') trimmed = trimmed[1..];
        while (trimmed.len > 0 and trimmed[trimmed.len - 1] <= ' ') trimmed = trimmed[0 .. trimmed.len - 1];
        if (trimmed.len > 0) {
            const message = try std.unicode.wtf16LeToWtf8Alloc(mc.gpa, trimmed);
            defer mc.gpa.free(message);
            try oop.virtual(EntityPlayerSP, "sendChatMessage", oop.cast(EntityPlayerSP, mc.the_player.?), .{message});
        }

        self.base.message.clearRetainingCapacity();
    } else {
        try oop.super(GuiSleepMP, "keyTyped", self, .{ char, key });
    }
}

/// java: GuiSleepMP.drawScreen(IIF)V
pub fn drawScreen(self: *GuiSleepMP, mouse_x: i32, mouse_y: i32, partial: f32) anyerror!void {
    try oop.super(GuiSleepMP, "drawScreen", self, .{ mouse_x, mouse_y, partial });
}

/// java: GuiSleepMP.actionPerformed(LGuiButton;)V
pub fn actionPerformed(self: *GuiSleepMP, button: *GuiButton) anyerror!void {
    if (button.id == 1) {
        try self.func_22115_j();
    } else {
        try oop.super(GuiSleepMP, "actionPerformed", self, .{button});
    }
}

/// java: GuiSleepMP.func_22115_j()V
fn func_22115_j(self: *GuiSleepMP) anyerror!void {
    const player = self.base.base.mc.the_player.?;
    if (oop.instanceOf(EntityClientPlayerMP, player)) {
        const handler = oop.cast(EntityClientPlayerMP, player).send_queue;
        const packet = try Packet19EntityAction.initAction(handler.gpa, &player.base.base, 3);
        handler.addToSendQueue(&packet.base);
    }
}
