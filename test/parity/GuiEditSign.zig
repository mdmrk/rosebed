const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const gpa = std.testing.allocator;

var closed: i32 = 0;
var repeat = false;

fn display(_: *mc.Minecraft, screen: ?*mc.GuiScreen) anyerror!void {
    closed += if (screen == null) 1 else 100;
}

fn enableRepeatEvents(on: bool) void {
    repeat = on;
}

// Java's chars as WTF-8, pairs joined.
fn fromChars(arena: std.mem.Allocator, token: []const u8) ![]const u8 {
    var ints: [64]i32 = undefined;
    const values = fixture.parseArray(i32, token, &ints);
    var units: [64]u16 = undefined;
    for (values, units[0..values.len]) |v, *u| u.* = std.mem.nativeToLittle(u16, @intCast(v));
    return std.unicode.wtf16LeToWtf8Alloc(arena, units[0..values.len]);
}

test "the sign editor types as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();

    const before = mc.Minecraft.lwjgl;
    defer mc.Minecraft.lwjgl = before;
    mc.Minecraft.lwjgl.enableRepeatEvents = &enableRepeatEvents;

    var world: mc.World = .{ .rand = .init(0) };
    var game: mc.Minecraft = .{ .gpa = gpa, .the_world = &world, .display_gui_screen_override = &display };
    var sign: mc.TileEntitySign = .{ .base = .init(), .gpa = arena.allocator() };
    var screen: mc.GuiEditSign = .init(&sign);
    defer screen.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/GuiEditSign.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("line")) {
            sign.sign_text[@intCast(r.arg(i32, 0))] = try fromChars(arena.allocator(), r.args[1]);
        } else if (r.is("open")) {
            screen.deinit(gpa);
            screen = .init(&sign);
            try screen.base.setWorldAndResolution(&game, r.arg(i32, 0), r.arg(i32, 1));
            const button = screen.base.control_list.items[0];
            try r.expect(i32, 0, @intCast(screen.base.control_list.items.len));
            try r.expect(i32, 1, button.id);
            try r.expect(i32, 2, button.x_position);
            try r.expect(i32, 3, button.y_position);
            try std.testing.expectEqualStrings(r.ret([]const u8, 4), button.display_string);
            try r.expect(bool, 5, repeat);
        } else if (r.is("key")) {
            try screen.keyTyped(@intCast(r.arg(i32, 0)), r.arg(i32, 1));
            try r.expect(i32, 0, screen.edit_line);
            try std.testing.expectEqualStrings(try fromChars(arena.allocator(), r.rets[1]), sign.sign_text[@intCast(screen.edit_line)]);
        } else if (r.is("update")) {
            try screen.updateScreen();
            try r.expect(i32, 0, screen.update_counter);
        } else if (r.is("act")) {
            const button = screen.base.control_list.items[0];
            button.id = r.arg(i32, 0);
            button.enabled = r.arg(bool, 1);
            closed = 0;
            try screen.actionPerformed(button);
            try r.expect(i32, 0, closed);
        } else if (r.is("close")) {
            try screen.onGuiClosed();
            try r.expect(bool, 0, repeat);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
