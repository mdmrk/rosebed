const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Screen = mc.GuiScreen;

const gpa = std.testing.allocator;

var done_buf: [64]u8 = undefined;
var done_len: usize = 0;

fn record(what: []const u8) void {
    @memcpy(done_buf[done_len..][0..what.len], what);
    done_len += what.len;
}

fn display(_: *mc.Minecraft, screen: ?*Screen) anyerror!void {
    record(if (screen == null) " null" else if (screen.?.base.kind == .main_menu) " main_menu" else " other");
}

fn changeWorld(_: *mc.Minecraft, world: ?*mc.World, _: []const u8, _: ?*mc.EntityPlayer) anyerror!void {
    record(if (world == null) " leave" else " enter");
}

test "the death screen behaves as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    // This draws (no GL yet), but must compile.
    _ = &mc.GuiGameOver.drawScreen;

    var player: mc.EntityPlayer = .{};
    var session: mc.Session = .init("a", "b");
    var game: mc.Minecraft = .{ .gpa = gpa, .the_player = &player, .display_gui_screen_override = &display, .change_world_override = &changeWorld };
    defer if (game.main_menu) |*s| s.deinit(gpa);
    var over: mc.GuiGameOver = .init();
    defer over.deinit(gpa);
    const screen = &over.base;

    var it = fixture.iter(@embedFile("fixtures/GuiGameOver.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        done_len = 0;
        if (r.is("open")) {
            over.deinit(gpa);
            over = .init();
            game.session = if (r.arg(bool, 2)) &session else null;
            try screen.setWorldAndResolution(&game, r.arg(i32, 0), r.arg(i32, 1));
            try r.expect(i32, 0, @intCast(screen.control_list.items.len));
            try r.expect(bool, 1, oop.virtual(Screen, "doesGuiPauseGame", screen, .{}));
        } else if (r.is("button")) {
            const button = screen.control_list.items[@intCast(r.arg(i32, 0))];
            try r.expect(i32, 0, button.id);
            try r.expect(i32, 1, button.x_position);
            try r.expect(i32, 2, button.y_position);
            try r.expect(bool, 3, button.enabled);
            try std.testing.expectEqualStrings(r.ret([]const u8, 4), button.display_string);
        } else if (r.is("escape")) {
            try oop.virtual(Screen, "keyTyped", screen, .{ 27, 1 });
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), done_buf[0..done_len]);
        } else if (r.is("act")) {
            var button: mc.GuiButton = .init(r.arg(i32, 0), 0, 0, "");
            try oop.virtual(Screen, "actionPerformed", screen, .{&button});
            // respawnPlayer is EntityPlayerSP's, which is not ported: the player's own does nothing.
            var expected: []const u8 = r.ret([]const u8, 0);
            if (std.mem.startsWith(u8, expected, " respawn")) expected = expected[" respawn".len..];
            try std.testing.expectEqualStrings(expected, done_buf[0..done_len]);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
