const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Screen = mc.GuiScreen;
const SelectWorld = mc.GuiSelectWorld;
const Comparator = mc.ISaveFormat.SaveFormatComparator;

const gpa = std.testing.allocator;

var log_buf: [1024]u8 = undefined;
var log_len: usize = 0;

fn note(comptime fmt: []const u8, args: anytype) void {
    const text = std.fmt.bufPrint(log_buf[log_len..], fmt ++ ";", args) catch unreachable;
    log_len += text.len;
}

fn logged() []const u8 {
    return if (log_len == 0) "-" else log_buf[0..log_len];
}

const Save = struct { file: [16]u8, file_len: usize, display: [16]u8, display_len: usize, played: i64, gone: bool = false };
var saves: [8]Save = undefined;
var save_count: usize = 0;

fn getSaveList(_: *anyopaque, list_gpa: std.mem.Allocator) anyerror![]*Comparator {
    var list: std.ArrayList(*Comparator) = .empty;
    for (saves[0..save_count]) |*s| {
        if (s.gone) continue;
        try list.append(list_gpa, try .init(list_gpa, s.file[0..s.file_len], s.display[0..s.display_len], s.played, 0, false));
    }
    return list.toOwnedSlice(list_gpa);
}

fn flushCache(_: *anyopaque) void {
    note("flush", .{});
}

fn deleteWorld(_: *anyopaque, name: []const u8) anyerror!void {
    note("delete {s}", .{name});
    for (saves[0..save_count]) |*s| {
        if (std.mem.eql(u8, s.file[0..s.file_len], name)) s.gone = true;
    }
}

var screen: SelectWorld = undefined;

fn display(game: *mc.Minecraft, shown: ?*Screen) anyerror!void {
    const s = shown orelse return note("null", .{});
    if (s == &screen.base) return note("self", .{});
    switch (s.base.kind) {
        .yes_no => {
            const q = &game.yes_no.?;
            note("GuiYesNo {s}|{s}|{s}|{s}|{d}", .{ q.message1, q.message2, q.field_22106_k, q.field_22105_l, q.world_number });
        },
        .create_world => note("GuiCreateWorld", .{}),
        .rename_world => note("GuiRenameWorld", .{}),
        .select_world => note("GuiSelectWorld", .{}),
        else => note("other", .{}),
    }
}

fn start(_: *mc.Minecraft, folder: []const u8, name: []const u8, seed: i64) anyerror!void {
    note("start {s}|{s}|{d}", .{ folder, name, seed });
}

fn order(buf: []u8) []const u8 {
    var len: usize = 0;
    for (screen.save_list) |s| {
        const text = std.fmt.bufPrint(buf[len..], "{s}{s}", .{ if (len == 0) "" else " ", s.getFileName() }) catch unreachable;
        len += text.len;
    }
    return if (len == 0) "-" else buf[0..len];
}

test "the world list screen is that of b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    // This draws (no GL yet), but must compile.
    _ = &SelectWorld.drawScreen;

    const old_offset = mc.Minecraft.utc_offset_seconds;
    defer mc.Minecraft.utc_offset_seconds = old_offset;

    var vtable: mc.ISaveFormat.VTable = undefined;
    vtable.getSaveList = getSaveList;
    vtable.flushCache = flushCache;
    vtable.deleteWorldDirectory = deleteWorld;
    var nothing: u8 = 0;

    var game: mc.Minecraft = .{ .gpa = gpa };
    game.save_loader = .{ .ptr = &nothing, .vtable = &vtable };
    game.display_gui_screen_override = &display;
    game.start_world_override = &start;
    defer {
        if (game.yes_no) |*s| s.deinit(gpa);
        if (game.create_world) |*s| s.deinit(gpa);
        if (game.rename_world) |*s| s.deinit(gpa);
    }

    var parent: SelectWorld = .init(undefined);
    var open = false;
    defer if (open) screen.deinit(gpa);
    var controller: ?*mc.PlayerController = null;
    defer if (controller) |c| gpa.destroy(oop.cast(mc.PlayerControllerSP, c));
    var fresh = true;

    var it = fixture.iter(@embedFile("fixtures/GuiSelectWorld.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("date")) {
            mc.Minecraft.utc_offset_seconds = r.arg(i32, 0);
            var buf: [32]u8 = undefined;
            const format: SelectWorld.DateFormat = .{};
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), format.format(&buf, r.arg(i64, 1)));
        } else if (r.is("save")) {
            if (fresh) save_count = 0;
            fresh = false;
            const s = &saves[save_count];
            save_count += 1;
            const file = r.arg([]const u8, 0);
            const shown = r.arg([]const u8, 1);
            s.* = .{ .file = undefined, .file_len = file.len, .display = undefined, .display_len = shown.len, .played = r.arg(i64, 2) };
            @memcpy(s.file[0..file.len], file);
            @memcpy(s.display[0..shown.len], shown);
        } else if (r.is("init")) {
            fresh = true;
            if (open) screen.deinit(gpa);
            screen = .init(&parent.base);
            open = true;
            screen.base.mc = &game;
            screen.base.width = r.arg(i32, 0);
            screen.base.height = r.arg(i32, 1);
            try oop.virtual(Screen, "initGui", &screen.base, .{});
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), screen.screen_title);
            try std.testing.expectEqualStrings(r.ret([]const u8, 1), screen.func_22087_f());
            try std.testing.expectEqualStrings(r.ret([]const u8, 2), screen.func_22088_h());
            try r.expect(i32, 3, screen.getSelectedWorld());
            var buf: [256]u8 = undefined;
            try std.testing.expectEqualStrings(r.ret([]const u8, 4), order(&buf));
        } else if (r.is("button")) {
            const b = screen.base.control_list.items[@intCast(r.arg(i32, 0))];
            try r.expect(i32, 0, b.id);
            try r.expect(i32, 1, b.x_position);
            try r.expect(i32, 2, b.y_position);
            try r.expect(i32, 3, b.width);
            try r.expect(i32, 4, b.height);
            try std.testing.expectEqualStrings(r.ret([]const u8, 5), b.display_string);
            try r.expect(bool, 6, b.enabled);
        } else if (r.is("name")) {
            const name = try screen.getSaveName(gpa, r.arg(i32, 0));
            defer gpa.free(name);
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), name);
            try std.testing.expectEqualStrings(r.ret([]const u8, 1), screen.getSaveFileName(r.arg(i32, 0)));
        } else if (r.is("act")) {
            _ = screen.onElementSelected(r.arg(i32, 0));
            var button: mc.GuiButton = .init(r.arg(i32, 1), 0, 0, "");
            button.enabled = r.arg(bool, 2);
            log_len = 0;
            const before = game.player_controller;
            try oop.virtual(Screen, "actionPerformed", &screen.base, .{&button});
            if (game.player_controller != before) {
                if (controller) |c| gpa.destroy(oop.cast(mc.PlayerControllerSP, c));
                controller = game.player_controller;
            }
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), logged());
            try r.expect(f32, 1, screen.world_slot_container.?.base.amount_scrolled);
        } else if (r.is("answer")) {
            log_len = 0;
            try oop.virtual(Screen, "deleteWorld", &screen.base, .{ r.arg(bool, 0), r.arg(i32, 1) });
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), logged());
            var buf: [256]u8 = undefined;
            try std.testing.expectEqualStrings(r.ret([]const u8, 1), order(&buf));
            try r.expect(i32, 2, screen.getSelectedWorld());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
