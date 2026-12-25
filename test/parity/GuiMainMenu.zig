const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Screen = mc.GuiScreen;
const StatList = mc.StatList;

const gpa = std.testing.allocator;

var shown: []const u8 = "none";
var repeat_events = false;

fn repeat(on: bool) void {
    repeat_events = on;
}

fn display(_: *mc.Minecraft, screen: ?*Screen) anyerror!void {
    const s = screen orelse {
        shown = "null";
        return;
    };
    shown = switch (s.base.kind) {
        .main_menu => "GuiMainMenu",
        .ingame_menu => "GuiIngameMenu",
        .multiplayer => "GuiMultiplayer",
        .stats => "GuiStats",
        .texture_packs => "GuiTexturePacks",
        .achievements => "GuiAchievements",
        .options => "GuiOptions",
        .connecting => "GuiConnecting",
        else => switch (s.screen.?) {
            .select_world => "GuiSelectWorld",
            else => "other",
        },
    };
}

fn changeWorld(_: *mc.Minecraft, _: ?*mc.World, _: []const u8, _: ?*mc.EntityPlayer) anyerror!void {}

fn noThread(screen: *mc.GuiConnecting) anyerror!void {
    screen.finished.store(true, .release);
}

fn act(screen: *Screen, id: i32, enabled: bool) !void {
    var button: mc.GuiButton = .init(id, 0, 0, "");
    button.enabled = enabled;
    shown = "none";
    try oop.virtual(Screen, "actionPerformed", screen, .{&button});
}

test "the title, pause, server, statistics and texture pack screens are those of b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    // These draw or need a mouse (no GL yet), but must compile.
    _ = &mc.GuiIngameMenu.drawScreen;
    _ = &mc.GuiMainMenu.drawScreen;
    _ = &mc.GuiMultiplayer.drawScreen;
    _ = &mc.GuiMultiplayer.mouseClicked;
    _ = &mc.GuiStats.drawScreen;
    _ = &mc.GuiTexturePacks.drawScreen;
    _ = &mc.GuiTexturePacks.mouseClicked;
    _ = &mc.GuiTexturePacks.mouseMovedOrUp;

    defer StatList.reset();
    StatList.reset();

    const old_repeat = mc.Minecraft.lwjgl.enableRepeatEvents;
    defer mc.Minecraft.lwjgl.enableRepeatEvents = old_repeat;
    mc.Minecraft.lwjgl.enableRepeatEvents = &repeat;

    var settings: mc.GameSettings = .initEmpty();
    settings.gpa = gpa;
    defer settings.deinit();
    var writer: mc.StatFileWriter = .{ .gpa = gpa };
    defer writer.field_25102_a.deinit(gpa);
    var session: mc.Session = .init("a", "b");
    var world: mc.World = .{ .rand = .init(0) };
    var game: mc.Minecraft = .{ .gpa = gpa, .io = std.testing.io, .game_settings = &settings, .stat_file_writer = &writer, .display_gui_screen_override = &display };
    // setIngameFocus then does nothing but stay focused.
    game.in_game_has_focus = true;
    defer {
        if (game.main_menu) |*s| s.deinit(gpa);
        if (game.ingame_menu) |*s| s.deinit(gpa);
        if (game.multiplayer) |*s| s.deinit(gpa);
        if (game.stats_screen) |*s| s.deinit(gpa);
        if (game.texture_packs) |*s| s.deinit(gpa);
        if (game.achievements) |*s| s.deinit(gpa);
        if (game.options_screen) |*s| s.deinit(gpa);
        if (game.connecting) |s| s.destroy();
    }

    game.change_world_override = &changeWorld;
    const launch = mc.GuiConnecting.launch;
    defer mc.GuiConnecting.launch = launch;
    mc.GuiConnecting.launch = &noThread;

    var parent: Screen = .init();
    var ingame_parent: mc.GuiIngameMenu = .init();
    var main: mc.GuiMainMenu = .init();
    defer main.deinit(gpa);
    var ingame: mc.GuiIngameMenu = .init();
    defer ingame.deinit(gpa);
    var multi: mc.GuiMultiplayer = .init(&ingame_parent.base);
    defer multi.deinit(gpa);
    var stats: mc.GuiStats = .init(&ingame_parent.base, &writer);
    defer stats.deinit(gpa);
    var packs: mc.GuiTexturePacks = .init(&parent);
    defer packs.deinit(gpa);
    var screen: *Screen = &main.base;
    var next_stat: i32 = 9000000;

    var it = fixture.iter(@embedFile("fixtures/GuiMainMenu.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("splash")) {
            mc.GuiMainMenu.rand = .init(r.arg(i64, 0));
            var menu: mc.GuiMainMenu = .init();
            defer menu.deinit(gpa);
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), menu.splash_text);
        } else if (r.is("main")) {
            main.deinit(gpa);
            main = .init();
            screen = &main.base;
            game.hide_quit_button = r.arg(bool, 2);
            game.session = if (r.arg(bool, 3)) &session else null;
            try screen.setWorldAndResolution(&game, r.arg(i32, 0), r.arg(i32, 1));
        } else if (r.is("count")) {
            try r.expect(i32, 0, @intCast(screen.control_list.items.len));
        } else if (r.is("button")) {
            const button = screen.control_list.items[@intCast(r.arg(i32, 0))];
            try r.expect(i32, 0, button.id);
            try r.expect(i32, 1, button.x_position);
            try r.expect(i32, 2, button.y_position);
            try r.expect(i32, 3, button.width);
            try r.expect(i32, 4, button.height);
            try std.testing.expectEqualStrings(r.ret([]const u8, 5), button.display_string);
            try r.expect(bool, 6, button.enabled);
        } else if (r.is("mainUpdate")) {
            shown = "none";
            try oop.virtual(Screen, "keyTyped", screen, .{ 27, 1 });
            var i: i32 = 0;
            while (i < r.arg(i32, 0)) : (i += 1) try oop.virtual(Screen, "updateScreen", screen, .{});
            try r.expect(f32, 0, main.update_counter);
            try std.testing.expectEqualStrings(r.ret([]const u8, 1), shown);
        } else if (r.is("mainAct")) {
            game.running = true;
            try act(screen, r.arg(i32, 0), true);
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), shown);
            try r.expect(bool, 1, game.running);
        } else if (r.is("ingame")) {
            ingame.deinit(gpa);
            ingame = .init();
            screen = &ingame.base;
            const kind = r.arg(i32, 2);
            game.the_world = if (kind == 0) null else &world;
            world.multiplayer_world = kind == 2;
            try screen.setWorldAndResolution(&game, r.arg(i32, 0), r.arg(i32, 1));
        } else if (r.is("ingameUpdate")) {
            var i: i32 = 0;
            while (i < r.arg(i32, 0)) : (i += 1) try oop.virtual(Screen, "updateScreen", screen, .{});
            try r.expect(i32, 0, ingame.update_counter);
        } else if (r.is("ingameAct")) {
            game.in_game_has_focus = true;
            try act(screen, r.arg(i32, 0), true);
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), shown);
        } else if (r.is("parseInt")) {
            try r.expect(i32, 0, mc.GuiMultiplayer.parseIntWithDefault(r.arg([]const u8, 0), r.arg(i32, 1)));
        } else if (r.is("multi")) {
            game.the_world = null;
            multi.deinit(gpa);
            multi = .init(&ingame_parent.base);
            screen = &multi.base;
            settings.last_server = r.arg([]const u8, 0);
            try screen.setWorldAndResolution(&game, r.arg(i32, 1), r.arg(i32, 2));
            const text = try multi.field_22111_h.?.getText(gpa);
            defer gpa.free(text);
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), text);
            try r.expect(bool, 1, multi.field_22111_h.?.is_focused);
            try r.expect(bool, 2, repeat_events);
        } else if (r.is("connect") or r.is("enter")) {
            shown = "none";
            var failed = false;
            const result = if (r.is("connect"))
                act(screen, 0, true)
            else
                oop.virtual(Screen, "keyTyped", screen, .{ 13, 28 });
            result catch |err| {
                try std.testing.expectEqual(error.ArrayIndexOutOfBounds, err);
                failed = true;
            };
            var buf: [512]u8 = undefined;
            const got = if (failed)
                "ArrayIndexOutOfBoundsException"
            else if (std.mem.eql(u8, shown, "GuiConnecting"))
                try std.fmt.bufPrint(&buf, "{s}, {d}", .{ multi.connect_host, multi.connect_port })
            else
                "none";
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), got);
            try std.testing.expectEqualStrings(r.ret([]const u8, 1), settings.last_server);
        } else if (r.is("cancel")) {
            try act(screen, 1, true);
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), shown);
        } else if (r.is("disabled")) {
            try act(screen, 1, false);
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), shown);
        } else if (r.is("type")) {
            try oop.virtual(Screen, "keyTyped", screen, .{ r.arg(u16, 0), r.arg(i32, 1) });
            const text = try multi.field_22111_h.?.getText(gpa);
            defer gpa.free(text);
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), text);
            try r.expect(bool, 1, screen.control_list.items[0].enabled);
        } else if (r.is("closed")) {
            try oop.virtual(Screen, "updateScreen", screen, .{});
            try oop.virtual(Screen, "onGuiClosed", screen, .{});
            try r.expect(bool, 0, repeat_events);
        } else if (r.is("stats")) {
            stats.deinit(gpa);
            stats = .init(&ingame_parent.base, &writer);
            screen = &stats.base;
            StatList.field_25185_d.clearRetainingCapacity();
            StatList.field_25186_c.clearRetainingCapacity();
            writer.field_25102_a.deinit(gpa);
            writer.field_25102_a = .empty;
            const block = mc.StatCrafting.init(next_stat, "b", 1);
            const item = mc.StatCrafting.init(next_stat + 1, "i", 256);
            next_stat += 2;
            try StatList.field_25185_d.append(StatList.allocator(), &block.base);
            try StatList.field_25186_c.append(StatList.allocator(), &item.base);
            _ = try writer.field_25102_a.put(gpa, &block.base, r.arg(i32, 2));
            _ = try writer.field_25102_a.put(gpa, &item.base, r.arg(i32, 3));
            try screen.setWorldAndResolution(&game, r.arg(i32, 0), r.arg(i32, 1));
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), stats.field_27154_i);
        } else if (r.is("statsAct")) {
            try act(screen, r.arg(i32, 0), r.arg(bool, 1));
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), shown);
            const current = stats.field_27155_p.?;
            const name = if (current == &stats.field_27151_l.base)
                "GuiSlotStatsGeneral"
            else if (current == &stats.field_27150_m.?.base.base)
                "GuiSlotStatsItem"
            else
                "GuiSlotStatsBlock";
            try std.testing.expectEqualStrings(r.ret([]const u8, 1), name);
        } else if (r.is("packs")) {
            if (r.arg(i32, 0) > 0) try oop.virtual(Screen, "updateScreen", &packs.base, .{});
            try r.expect(i32, 0, packs.field_6454_o);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
