const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Screen = mc.GuiScreen;
const CreateWorld = mc.GuiCreateWorld;

const gpa = std.testing.allocator;

var parent: Screen = undefined;
var shown_buf: [128]u8 = undefined;
var shown_len: usize = 0;
var started_buf: [512]u8 = undefined;
var started: []const u8 = "-";
var seed: i64 = 0;
var repeat_events = false;

fn repeat(on: bool) void {
    repeat_events = on;
}

fn display(_: *mc.Minecraft, screen: ?*Screen) anyerror!void {
    const name = if (screen == null) " null" else if (screen.? == &parent) " parent" else " other";
    @memcpy(shown_buf[shown_len..][0..name.len], name);
    shown_len += name.len;
}

fn start(game: *mc.Minecraft, folder: []const u8, name: []const u8, value: i64) anyerror!void {
    const controller = game.player_controller.?;
    started = try std.fmt.bufPrint(&started_buf, "{s}|{s}|{}", .{ folder, name, controller.kind == .sp });
    seed = value;
    gpa.destroy(oop.cast(mc.PlayerControllerSP, controller));
    game.player_controller = null;
}

const Saves = struct {
    taken: std.ArrayList([]const u8) = .empty,

    fn getWorldInfo(ptr: *anyopaque, name: []const u8) anyerror!?mc.WorldInfo {
        const self: *Saves = @ptrCast(@alignCast(ptr));
        for (self.taken.items) |taken| {
            if (std.mem.eql(u8, taken, name)) return try mc.WorldInfo.initSeed(gpa, 0, "x");
        }
        return null;
    }
};

// What Out.s escapes.
fn unescape(text: []const u8, buf: []u8) []const u8 {
    var n: usize = 0;
    var i: usize = 0;
    while (i < text.len) : (i += 1) {
        var c = text[i];
        if (c == '\\') {
            i += 1;
            c = switch (text[i]) {
                't' => '\t',
                'n' => '\n',
                'r' => '\r',
                else => text[i],
            };
        }
        buf[n] = c;
        n += 1;
    }
    return buf[0..n];
}

fn expectText(expected: []const u8, actual: []const u8) !void {
    var buf: [512]u8 = undefined;
    try std.testing.expectEqualStrings(unescape(expected, &buf), actual);
}

fn expectStarted(r: *const fixture.Record) !void {
    try std.testing.expectEqualStrings(r.ret([]const u8, 0), shown_buf[0..shown_len]);
    try expectText(r.ret([]const u8, 1), started);
    // A random seed cannot be compared.
    if (!r.ret(bool, 3) and !std.mem.eql(u8, started, "-")) try r.expect(i64, 2, seed);
}

test "the new world screen behaves as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    // This draws (no GL yet), but must compile.
    _ = &CreateWorld.drawScreen;

    const old_repeat = mc.Minecraft.lwjgl.enableRepeatEvents;
    defer mc.Minecraft.lwjgl.enableRepeatEvents = old_repeat;
    mc.Minecraft.lwjgl.enableRepeatEvents = &repeat;

    var saves: Saves = .{};
    defer saves.taken.deinit(gpa);
    var vtable: mc.ISaveFormat.VTable = undefined;
    vtable.getWorldInfo = &Saves.getWorldInfo;
    var sounds: mc.SoundManager = .init(gpa);
    defer sounds.deinit();
    var game: mc.Minecraft = .{
        .gpa = gpa,
        .snd_manager = &sounds,
        .save_loader = .{ .ptr = &saves, .vtable = &vtable },
        .display_gui_screen_override = &display,
        .start_world_override = &start,
    };
    parent = .init();
    var world: CreateWorld = .init(&parent);
    defer world.deinit(gpa);
    const screen = &world.base;

    var it = fixture.iter(@embedFile("fixtures/GuiCreateWorld.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        shown_len = 0;
        started = "-";
        if (r.is("saves")) {
            saves.taken.clearRetainingCapacity();
        } else if (r.is("taken")) {
            try saves.taken.append(gpa, r.arg([]const u8, 0));
        } else if (r.is("open")) {
            world.deinit(gpa);
            world = .init(&parent);
            try screen.setWorldAndResolution(&game, r.arg(i32, 0), r.arg(i32, 1));
            try r.expect(i32, 0, @intCast(screen.control_list.items.len));
            try r.expect(bool, 1, repeat_events);
        } else if (r.is("button")) {
            const button = screen.control_list.items[@intCast(r.arg(i32, 0))];
            try r.expect(i32, 0, button.id);
            try r.expect(i32, 1, button.x_position);
            try r.expect(i32, 2, button.y_position);
            try std.testing.expectEqualStrings(r.ret([]const u8, 3), button.display_string);
        } else if (r.is("state")) {
            const name = &world.textbox_world_name.?;
            const seed_box = &world.textbox_seed.?;
            const name_text = try name.getText(gpa);
            defer gpa.free(name_text);
            const seed_text = try seed_box.getText(gpa);
            defer gpa.free(seed_text);
            try expectText(r.ret([]const u8, 0), name_text);
            try expectText(r.ret([]const u8, 1), seed_text);
            try r.expect(bool, 2, name.is_focused);
            try r.expect(bool, 3, seed_box.is_focused);
            try expectText(r.ret([]const u8, 4), world.folder_name);
            try r.expect(bool, 5, screen.control_list.items[0].enabled);
            try r.expect(i32, 6, name.cursor_counter);
            try r.expect(i32, 7, seed_box.cursor_counter);
        } else if (r.is("seed")) {
            var buf: [64]u8 = undefined;
            try world.textbox_seed.?.setText(unescape(r.arg([]const u8, 0), &buf));
        } else if (r.is("update")) {
            try oop.virtual(Screen, "updateScreen", screen, .{});
        } else if (r.is("next")) {
            oop.virtual(Screen, "selectNextField", screen, .{});
        } else if (r.is("click")) {
            try oop.virtual(Screen, "mouseClicked", screen, .{ r.arg(i32, 0), r.arg(i32, 1), 0 });
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), shown_buf[0..shown_len]);
            try expectText(r.ret([]const u8, 1), started);
        } else if (r.is("key")) {
            try oop.virtual(Screen, "keyTyped", screen, .{ @as(u16, @intCast(r.arg(i32, 0))), r.arg(i32, 1) });
            try expectStarted(r);
        } else if (r.is("act")) {
            var button: mc.GuiButton = .init(r.arg(i32, 0), 0, 0, "");
            try oop.virtual(Screen, "actionPerformed", screen, .{&button});
            try expectStarted(r);
        } else if (r.is("close")) {
            try oop.virtual(Screen, "onGuiClosed", screen, .{});
            try r.expect(bool, 0, repeat_events);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
