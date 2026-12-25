const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Screen = mc.GuiScreen;
const Connecting = mc.GuiConnecting;

const gpa = std.testing.allocator;

var shown: []const u8 = "none";
var failure: ?anyerror = null;

fn display(_: *mc.Minecraft, screen: ?*Screen) anyerror!void {
    shown = if (screen.?.base.kind == .main_menu) "main_menu" else "other";
}

fn changeWorld(_: *mc.Minecraft, _: ?*mc.World, _: []const u8, _: ?*mc.EntityPlayer) anyerror!void {}

fn noThread(screen: *Connecting) anyerror!void {
    screen.failure = failure;
    screen.finished.store(true, .release);
}

test "the connecting screen behaves as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    // This draws (no GL yet), but must compile, as must the thread.
    _ = &Connecting.drawScreen;
    _ = Connecting.launch;

    const launch = Connecting.launch;
    defer Connecting.launch = launch;
    Connecting.launch = &noThread;

    var game: mc.Minecraft = .{ .gpa = gpa, .display_gui_screen_override = &display, .change_world_override = &changeWorld };
    defer {
        if (game.connecting) |s| s.destroy();
        if (game.main_menu) |*s| s.deinit(gpa);
        if (game.connect_failed) |*s| s.deinit(gpa);
    }

    var it = fixture.iter(@embedFile("fixtures/GuiConnecting.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        shown = "none";
        if (r.is("open")) {
            failure = null;
            const screen = try game.newConnecting("localhost", 25565);
            screen.mc = &game;
            screen.width = r.arg(i32, 0);
            screen.height = r.arg(i32, 1);
            try oop.virtual(Screen, "initGui", screen, .{});
            const button = screen.control_list.items[0];
            try r.expect(i32, 0, @intCast(screen.control_list.items.len));
            try r.expect(i32, 1, button.id);
            try r.expect(i32, 2, button.x_position);
            try r.expect(i32, 3, button.y_position);
            try std.testing.expectEqualStrings(r.ret([]const u8, 4), button.display_string);
            try oop.virtual(Screen, "updateScreen", screen, .{});
        } else if (r.is("escape")) {
            try oop.virtual(Screen, "keyTyped", &game.connecting.?.base, .{ 27, 1 });
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), shown);
        } else if (r.is("act")) {
            var button: mc.GuiButton = .init(r.arg(i32, 0), 0, 0, "");
            try oop.virtual(Screen, "actionPerformed", &game.connecting.?.base, .{&button});
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), shown);
            try r.expect(bool, 1, game.connecting.?.isCancelled());
        } else if (r.is("failure")) {
            failure = if (std.mem.eql(u8, r.arg([]const u8, 0), "refused")) error.ConnectionRefused else error.UnknownHostName;
            const screen = try game.newConnecting(r.arg([]const u8, 1), 1);
            try oop.virtual(Screen, "updateScreen", screen, .{});
            try std.testing.expectEqualStrings("other", shown);
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), game.connect_failed.?.error_detail);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
