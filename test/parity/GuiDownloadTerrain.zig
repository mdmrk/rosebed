const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Screen = mc.GuiScreen;
const Button = mc.GuiButton;
const Minecraft = mc.Minecraft;
const Handler = mc.NetClientHandler;

var log: std.Io.Writer.Allocating = undefined;
var parent: Screen = .{};
var world_name: []const u8 = "";
var repeat = false;

fn print(comptime format: []const u8, args: anytype) void {
    log.writer.print(format, args) catch @panic("OOM");
}

fn display(_: *Minecraft, screen: ?*Screen) anyerror!void {
    print("d {s};", .{if (screen == &parent) "parent" else "other"});
}

fn deleteWorld(_: *Screen, yes: bool, world: i32) anyerror!void {
    print("w {d} {d};", .{ @intFromBool(yes), world });
}

fn enableRepeatEvents(value: bool) void {
    repeat = value;
}

const Net = struct {
    fn read(_: *Handler) anyerror!void {
        print("r;", .{});
    }
    fn refused(_: *Handler, packet: *mc.NetworkManager.Packet) void {
        packet.release();
    }
    fn add(_: *Handler, packet: *mc.NetworkManager.Packet) void {
        print("p {d};", .{packet.getPacketId()});
        packet.release();
    }
    const overrides: Handler.Overrides = .{ .processReadPackets = read, .func_28117_a = refused, .addToSendQueue = add };
};

const Saves = struct {
    var gpa: std.mem.Allocator = undefined;

    fn getWorldInfo(_: *anyopaque, folder: []const u8) anyerror!?mc.WorldInfo {
        print("i {s};", .{folder});
        return try mc.WorldInfo.initSeed(gpa, 0, world_name);
    }
    fn renameWorld(_: *anyopaque, folder: []const u8, name: []const u8) anyerror!void {
        print("n {s}|{s};", .{ folder, name });
    }
};

fn deletes(self: *mc.GuiYesNo, id: i32) !void {
    var button: Button = .init(id, 0, 0, "");
    try oop.virtual(Screen, "actionPerformed", &self.base, .{&button});
}

fn printButton(button: *Button) void {
    var option: i32 = -1;
    if (button.base.kind == .small_button) {
        if (oop.cast(mc.GuiSmallButton, button).returnEnumOptions()) |o| option = o.returnEnumOrdinal();
    }
    print("b {d} {d} {d} {d} {d} {d} {d} {s};", .{ button.id, button.x_position, button.y_position, button.width, button.height, @intFromBool(button.enabled), option, button.display_string });
}

fn printControls(screen: *Screen) void {
    for (screen.control_list.items) |button| printButton(button);
}

fn printRename(gpa: std.mem.Allocator, screen: *mc.GuiRenameWorld) !void {
    printControls(&screen.base);
    const field = &screen.field_22114_h.?;
    const text = try field.getText(gpa);
    defer gpa.free(text);
    print("t {d} {s};", .{ @intFromBool(field.is_focused), text });
}

fn expectLog(r: *const fixture.Record, from: usize) !void {
    var text: [4096]i8 = undefined;
    try std.testing.expectEqualStrings(std.mem.sliceAsBytes(fixture.parseArray(i8, r.rets[from], &text)), log.written());
    log.clearRetainingCapacity();
}

fn expectState(r: *const fixture.Record) !void {
    try r.expect(bool, 0, repeat);
    try expectLog(r, 1);
}

test "the small screens behave as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(std.testing.allocator);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const gpa = arena.allocator();
    log = .init(std.testing.allocator);
    defer log.deinit();

    const saved_lwjgl = Minecraft.lwjgl;
    defer Minecraft.lwjgl = saved_lwjgl;
    Minecraft.lwjgl.enableRepeatEvents = enableRepeatEvents;
    repeat = false;
    parent = .init();
    parent.delete_world_override = deleteWorld;

    var sounds: mc.SoundManager = .init(gpa);
    defer sounds.deinit();
    Saves.gpa = gpa;
    var vtable: mc.ISaveFormat.VTable = undefined;
    vtable.getWorldInfo = Saves.getWorldInfo;
    vtable.renameWorld = Saves.renameWorld;
    var context: u8 = 0;
    var game: Minecraft = .{ .gpa = gpa, .io = std.testing.io, .snd_manager = &sounds, .display_gui_screen_override = display, .save_loader = .{ .ptr = &context, .vtable = &vtable } };

    var reader: std.Io.Reader = .fixed("");
    var writer: std.Io.Writer.Discarding = .init(&.{});
    const handler = try Handler.initStreams(gpa, std.testing.io, &game, &reader, &writer.writer);
    handler.overrides = &Net.overrides;

    var download: mc.GuiDownloadTerrain = undefined;
    var yes_no: mc.GuiYesNo = undefined;
    var rename: mc.GuiRenameWorld = undefined;
    var yes_text: [16]u8 = undefined;
    var folder: [16]u8 = undefined;

    var it = fixture.iter(@embedFile("fixtures/GuiDownloadTerrain.tsv"));
    while (it.next()) |rec| {
        try cov.handled(std.testing.allocator, &rec);
        const r = &rec;
        if (r.is("download")) {
            download = .init(handler);
            try download.base.setWorldAndResolution(&game, r.arg(i32, 0), r.arg(i32, 1));
            log.clearRetainingCapacity();
            printControls(&download.base);
            try expectState(r);
        } else if (r.is("downloadUpdate")) {
            try oop.virtual(Screen, "updateScreen", &download.base, .{});
            try expectState(r);
        } else if (r.is("downloadInput")) {
            try oop.virtual(Screen, "keyTyped", &download.base, .{ 'a', 1 });
            var button: Button = .init(0, 0, 0, "");
            try oop.virtual(Screen, "actionPerformed", &download.base, .{&button});
            try expectState(r);
        } else if (r.is("error")) {
            var screen: mc.GuiErrorScreen = .init();
            try screen.base.setWorldAndResolution(&game, 320, 240);
            for (0..@intCast(r.arg(i32, 0))) |_| try oop.virtual(Screen, "updateScreen", &screen.base, .{});
            try oop.virtual(Screen, "keyTyped", &screen.base, .{ 'a', 1 });
            var button: Button = .init(0, 0, 0, "");
            try oop.virtual(Screen, "actionPerformed", &screen.base, .{&button});
            printControls(&screen.base);
            try r.expect(i32, 0, screen.field_28098_a);
            try expectLog(r, 1);
        } else if (r.is("yesno")) {
            const yes = try std.fmt.bufPrint(&yes_text, "yes {d}", .{r.arg(i32, 0)});
            yes_no = .init(&parent, "one", "two", yes, "no", r.arg(i32, 3));
            try yes_no.base.setWorldAndResolution(&game, r.arg(i32, 1), r.arg(i32, 2));
            log.clearRetainingCapacity();
            printControls(&yes_no.base);
            try expectState(r);
        } else if (r.is("yesnoAct")) {
            try deletes(&yes_no, r.arg(i32, 0));
            try expectState(r);
        } else if (r.is("rename")) {
            var name_buf: [128]i8 = undefined;
            world_name = try gpa.dupe(u8, std.mem.sliceAsBytes(fixture.parseArray(i8, r.args[3], &name_buf)));
            rename = .init(&parent, try std.fmt.bufPrint(&folder, "folder {d}", .{r.arg(i32, 0)}));
            try rename.base.setWorldAndResolution(&game, r.arg(i32, 1), r.arg(i32, 2));
            try printRename(gpa, &rename);
            try expectState(r);
        } else if (r.is("renameKey")) {
            try oop.virtual(Screen, "keyTyped", &rename.base, .{ @as(u16, @intCast(r.arg(i32, 0))), r.arg(i32, 1) });
            try printRename(gpa, &rename);
            try expectState(r);
        } else if (r.is("renameClick")) {
            try oop.virtual(Screen, "mouseClicked", &rename.base, .{ r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2) });
            try printRename(gpa, &rename);
            try expectState(r);
        } else if (r.is("renameAct")) {
            var button: Button = .init(r.arg(i32, 0), 0, 0, "");
            button.enabled = r.arg(bool, 1);
            try oop.virtual(Screen, "actionPerformed", &rename.base, .{&button});
            try expectState(r);
        } else if (r.is("renameUpdate")) {
            const before = rename.field_22114_h.?.cursor_counter;
            try oop.virtual(Screen, "updateScreen", &rename.base, .{});
            try std.testing.expectEqual(before + 1, rename.field_22114_h.?.cursor_counter);
            try expectState(r);
        } else if (r.is("renameClosed")) {
            try oop.virtual(Screen, "onGuiClosed", &rename.base, .{});
            try expectState(r);
        } else if (r.is("small")) {
            const id = r.arg(i32, 0);
            const x = r.arg(i32, 1);
            const y = r.arg(i32, 2);
            var plain: mc.GuiSmallButton = .init(id, x, y, "plain");
            var sized: mc.GuiSmallButton = .initSized(id, x, y, r.arg(i32, 3), r.arg(i32, 4), "sized");
            var option: mc.GuiSmallButton = .initOption(id, x, y, mc.EnumOptions.getEnumOptions(r.arg(i32, 5)), "option");
            for ([_]*mc.GuiSmallButton{ &plain, &sized, &option }) |button| printButton(&button.base);
            try expectState(r);
        } else try cov.skip(std.testing.allocator, &rec);
    }
    try cov.finish();
}
