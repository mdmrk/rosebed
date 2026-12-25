const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Screen = mc.GuiScreen;

const gpa = std.testing.allocator;

var shown: []const u8 = "none";

fn display(_: *mc.Minecraft, screen: ?*Screen) anyerror!void {
    shown = if (screen.?.screen == .main_menu) "main_menu" else "other";
}

test "the disconnect and save conflict screens are those of b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var game: mc.Minecraft = .{ .gpa = gpa, .display_gui_screen_override = &display };
    defer game.stub_screens.getPtr(.main_menu).deinit(gpa);
    var failed: ?mc.GuiConnectFailed = null;
    defer if (failed) |*s| s.deinit(gpa);
    var conflict: mc.GuiConflictWarning = .init();
    defer conflict.deinit(gpa);
    var screen: *Screen = &conflict.base;

    var it = fixture.iter(@embedFile("fixtures/GuiConnectFailed.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("failed")) {
            if (failed) |*s| s.deinit(gpa);
            failed = null;
            const count = r.arg(i32, 2);
            const one = [_]java.Format.Arg{.{ .string = r.arg([]const u8, 3) }};
            const args: ?[]const java.Format.Arg = if (count < 0) null else one[0..@intCast(count)];
            failed = try mc.GuiConnectFailed.init(gpa, r.arg([]const u8, 0), r.arg([]const u8, 1), args);
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), failed.?.error_message);
            try std.testing.expectEqualStrings(r.ret([]const u8, 1), failed.?.error_detail);
        } else if (r.is("open")) {
            screen = &failed.?.base;
            try screen.setWorldAndResolution(&game, r.arg(i32, 0), r.arg(i32, 1));
        } else if (r.is("conflict")) {
            conflict.deinit(gpa);
            conflict = .init();
            screen = &conflict.base;
            try screen.setWorldAndResolution(&game, r.arg(i32, 0), r.arg(i32, 1));
        } else if (r.is("button")) {
            const button = screen.control_list.items[0];
            try r.expect(i32, 0, @intCast(screen.control_list.items.len));
            try r.expect(i32, 1, button.id);
            try r.expect(i32, 2, button.x_position);
            try r.expect(i32, 3, button.y_position);
            try std.testing.expectEqualStrings(r.ret([]const u8, 4), button.display_string);
        } else if (r.is("escape")) {
            shown = "none";
            try oop.virtual(Screen, "keyTyped", screen, .{ 27, 1 });
            try oop.virtual(Screen, "updateScreen", screen, .{});
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), shown);
        } else if (r.is("update")) {
            var i: i32 = 0;
            while (i < r.arg(i32, 0)) : (i += 1) try oop.virtual(Screen, "updateScreen", screen, .{});
            try r.expect(i32, 0, conflict.update_counter);
        } else if (r.is("act")) {
            var button: mc.GuiButton = .init(r.arg(i32, 0), 0, 0, "");
            button.enabled = r.arg(bool, 1);
            shown = "none";
            try oop.virtual(Screen, "actionPerformed", screen, .{&button});
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), shown);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
