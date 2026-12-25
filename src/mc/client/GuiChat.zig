const std = @import("std");

const java = @import("java");

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const ChatAllowedCharacters = @import("../misc/ChatAllowedCharacters.zig");
const GuiScreen = @import("GuiScreen.zig");
const Minecraft = @import("Minecraft.zig");

const int = java.int;
const oop = java.oop;

const GuiChat = @This();

pub const Base = GuiScreen;

/// java: GuiChat.<clinit>()V
const field_20082_i = ChatAllowedCharacters.allowedCharacters;

// TODO(port: client-10) EntityPlayerSP.sendChatMessage, which EntityClientPlayerMP overrides to send Packet3Chat
pub var send_chat_message: *const fn (*EntityPlayer, []const u8) anyerror!void = sendChatMessageMissing;

fn sendChatMessageMissing(_: *EntityPlayer, _: []const u8) anyerror!void {
    @panic("TODO(port: client-10)");
}

base: GuiScreen,
// UTF-16, as a Java String counts it.
message: std.ArrayList(u16) = .empty,
update_counter: i32 = 0,

/// java: GuiChat.<init>()V
pub fn init() GuiChat {
    var base: GuiScreen = .init();
    base.base.kind = .chat;
    return .{ .base = base };
}

pub fn deinit(self: *GuiChat, gpa: std.mem.Allocator) void {
    self.message.deinit(gpa);
    self.base.deinit(gpa);
}

/// java: GuiChat.initGui()V
pub fn initGui(_: *GuiChat) anyerror!void {
    Minecraft.lwjgl.enableRepeatEvents(true);
}

/// java: GuiChat.onGuiClosed()V
pub fn onGuiClosed(_: *GuiChat) anyerror!void {
    Minecraft.lwjgl.enableRepeatEvents(false);
}

/// java: GuiChat.updateScreen()V
pub fn updateScreen(self: *GuiChat) anyerror!void {
    self.update_counter +%= 1;
}

/// java: GuiChat.keyTyped(CI)V
pub fn keyTyped(self: *GuiChat, var1: u16, var2: i32) anyerror!void {
    const mc = self.base.mc;
    if (var2 == 1) {
        try mc.displayGuiScreen(null);
    } else if (var2 == 28) {
        var var3: []const u16 = self.message.items;
        while (var3.len > 0 and var3[0] <= ' ') var3 = var3[1..];
        while (var3.len > 0 and var3[var3.len - 1] <= ' ') var3 = var3[0 .. var3.len - 1];
        if (var3.len > 0) {
            const var4 = try std.unicode.wtf16LeToWtf8Alloc(mc.gpa, var3);
            defer mc.gpa.free(var4);
            if (!mc.lineIsCommand(var4)) {
                try send_chat_message(mc.the_player.?, var4);
            }
        }

        try mc.displayGuiScreen(null);
    } else {
        if (var2 == 14 and self.message.items.len > 0) {
            _ = self.message.pop();
        }

        if (std.mem.indexOfScalar(u16, field_20082_i, var1) != null and self.message.items.len < 100) {
            try self.message.append(mc.gpa, var1);
        }
    }
}

/// java: GuiChat.drawScreen(IIF)V
pub fn drawScreen(self: *GuiChat, var1: i32, var2: i32, var3: f32) anyerror!void {
    const gpa = self.base.mc.gpa;
    self.base.base.drawRect(2, self.base.height -% 14, self.base.width -% 2, self.base.height -% 2, std.math.minInt(i32));
    const message = try std.unicode.wtf16LeToWtf8Alloc(gpa, self.message.items);
    defer gpa.free(message);
    const cursor = int.irem(int.idiv(self.update_counter, 6), 2) == 0;
    const line = try std.mem.concat(gpa, u8, &.{ "> ", message, if (cursor) "_" else "" });
    defer gpa.free(line);
    self.base.base.drawString(self.base.font_renderer, line, 4, self.base.height -% 12, 14737632);
    try oop.super(GuiChat, "drawScreen", self, .{ var1, var2, var3 });
}

/// java: GuiChat.mouseClicked(III)V
pub fn mouseClicked(self: *GuiChat, var1: i32, var2: i32, var3: i32) anyerror!void {
    if (var3 == 0) {
        const mc = self.base.mc;
        if (mc.ingame_gui.field_933_a) |name| {
            if (self.message.items.len > 0 and self.message.items[self.message.items.len - 1] != ' ') {
                try self.message.append(mc.gpa, ' ');
            }

            const units = try std.unicode.wtf8ToWtf16LeAlloc(mc.gpa, name);
            defer mc.gpa.free(units);
            try self.message.appendSlice(mc.gpa, units);
            const var4 = 100;
            if (self.message.items.len > var4) {
                self.message.shrinkRetainingCapacity(var4);
            }
        } else {
            try oop.super(GuiChat, "mouseClicked", self, .{ var1, var2, var3 });
        }
    }
}
