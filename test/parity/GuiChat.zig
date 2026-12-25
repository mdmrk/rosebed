const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Screen = mc.GuiScreen;
const Chat = mc.GuiChat;

const gpa = std.testing.allocator;

var shown: []const u8 = "none";
var sent_buf: [512]u8 = undefined;
var sent: []const u8 = "-";
var repeat_events = false;

fn display(_: *mc.Minecraft, screen: ?*Screen) anyerror!void {
    shown = if (screen == null) "null" else "other";
}

fn send(_: *mc.EntityPlayer, message: []const u8) anyerror!void {
    sent = sent_buf[0..message.len];
    @memcpy(sent_buf[0..message.len], message);
}

fn repeat(on: bool) void {
    repeat_events = on;
}

fn expectMessage(expected: []const u8, chat: *const Chat) !void {
    const message = try std.unicode.wtf16LeToWtf8Alloc(gpa, chat.message.items);
    defer gpa.free(message);
    try std.testing.expectEqualStrings(expected, message);
}

test "the chat screen edits and sends as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    // This draws (no GL yet), but must compile.
    _ = &Chat.drawScreen;

    const old_repeat = mc.Minecraft.lwjgl.enableRepeatEvents;
    defer mc.Minecraft.lwjgl.enableRepeatEvents = old_repeat;
    mc.Minecraft.lwjgl.enableRepeatEvents = &repeat;
    const old_send = Chat.send_chat_message;
    defer Chat.send_chat_message = old_send;
    Chat.send_chat_message = &send;

    var player: mc.EntityPlayer = .{};
    var game: mc.Minecraft = .{ .gpa = gpa, .the_player = &player, .display_gui_screen_override = &display };
    var chat: Chat = .init();
    defer chat.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/GuiChat.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        shown = "none";
        sent = "-";
        if (r.is("new")) {
            chat.deinit(gpa);
            chat = .init();
            chat.base.mc = &game;
        } else if (r.is("init")) {
            try chat.initGui();
            try r.expect(bool, 0, repeat_events);
        } else if (r.is("update")) {
            try chat.updateScreen();
            try r.expect(i32, 0, chat.update_counter);
        } else if (r.is("click")) {
            game.ingame_gui.field_933_a = if (r.arg(bool, 1)) r.arg([]const u8, 2) else null;
            try chat.mouseClicked(3, 4, r.arg(i32, 0));
            try expectMessage(r.ret([]const u8, 0), &chat);
        } else if (r.is("key")) {
            try chat.keyTyped(@intCast(r.arg(i32, 0)), r.arg(i32, 1));
            try expectMessage(r.ret([]const u8, 0), &chat);
            try std.testing.expectEqualStrings(r.ret([]const u8, 1), shown);
            try std.testing.expectEqualStrings(r.ret([]const u8, 2), sent);
        } else if (r.is("close")) {
            try chat.onGuiClosed();
            try r.expect(bool, 0, repeat_events);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
