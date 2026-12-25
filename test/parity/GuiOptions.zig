const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Screen = mc.GuiScreen;
const Button = mc.GuiButton;
const Settings = mc.GameSettings;

const gpa = std.testing.allocator;

var shown: []const u8 = "none";

fn display(_: *mc.Minecraft, screen: ?*Screen) anyerror!void {
    shown = switch (screen.?.base.kind) {
        .video_settings => "video_settings",
        .controls => "controls",
        else => "parent",
    };
}

fn expectState(r: *const fixture.Record, s: *const Settings) !void {
    try r.expect(f32, 0, s.music_volume);
    try r.expect(f32, 1, s.sound_volume);
    try r.expect(f32, 2, s.mouse_sensitivity);
    try r.expect(bool, 3, s.invert_mouse);
    try r.expect(i32, 4, s.difficulty);
    try r.expect(i32, 5, s.gui_scale);
    try r.expect(i32, 6, s.render_distance);
    try r.expect(bool, 7, s.fancy_graphics);
}

fn expectButton(r: *const fixture.Record, b: *Button) !void {
    try r.expect(i32, 0, b.id);
    try r.expect(i32, 1, b.x_position);
    try r.expect(i32, 2, b.y_position);
    try r.expect(i32, 3, b.width);
    try r.expect(i32, 4, b.height);
    try r.expect(i32, 5, oop.virtual(Button, "getHoverState", b, .{true}));
    const small = oop.instanceOf(mc.GuiSmallButton, b);
    const slider = oop.instanceOf(mc.GuiSlider, b);
    try r.expect(bool, 6, small);
    try r.expect(bool, 7, slider);
    try r.expect(f32, 8, if (slider) oop.cast(mc.GuiSlider, b).slider_value else 0.0);
    try r.expect(bool, 9, slider and oop.cast(mc.GuiSlider, b).dragging);
    try std.testing.expectEqualStrings(r.ret([]const u8, 10), b.display_string);
}

test "the options, video and controls screens behave as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    mc.SoundManager.loaded = true;
    mc.SoundManager.snd_system = mc.SoundManager.SoundSystem.silent;
    defer {
        mc.SoundManager.loaded = false;
        mc.SoundManager.snd_system = null;
    }
    var sounds: mc.SoundManager = .init(gpa);
    defer sounds.deinit();

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var path_buf: [std.fs.max_path_bytes]u8 = undefined;
    const path = try std.fmt.bufPrint(&path_buf, ".zig-cache/tmp/{s}/options.txt", .{tmp.sub_path});

    // Changing a video setting reloads the renderers, which the Java fixture's stand-in ignores.
    const Renderers = struct {
        fn ignore(_: mc.Minecraft.RenderGlobal.Call) i32 {
            return 0;
        }
    };
    mc.Minecraft.RenderGlobal.sink = Renderers.ignore;
    defer mc.Minecraft.RenderGlobal.sink = null;

    var settings: Settings = .initEmpty();
    var game: mc.Minecraft = .{ .gpa = gpa, .snd_manager = &sounds, .game_settings = &settings, .display_gui_screen_override = &display };
    defer if (game.video_settings) |*s| s.deinit(gpa);
    defer if (game.controls) |*s| s.deinit(gpa);
    var parent: Screen = .init();

    const options = try gpa.create(mc.GuiOptions);
    defer gpa.destroy(options);
    const video = try gpa.create(mc.GuiVideoSettings);
    defer gpa.destroy(video);
    var controls: mc.GuiControls = undefined;
    var screen: ?*Screen = null;
    defer if (screen) |s| s.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/GuiOptions.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("settings")) {
            settings = .initEmpty();
            settings.gpa = gpa;
            settings.io = std.testing.io;
            settings.mc = &game;
            settings.options_file = path;
            settings.music_volume = r.arg(f32, 0);
            settings.sound_volume = r.arg(f32, 1);
            settings.mouse_sensitivity = r.arg(f32, 2);
            settings.invert_mouse = r.arg(bool, 3);
            settings.difficulty = r.arg(i32, 4);
            settings.gui_scale = r.arg(i32, 5);
            settings.render_distance = r.arg(i32, 6);
            settings.fancy_graphics = r.arg(bool, 7);
            game.display_width = r.arg(i32, 8);
            game.display_height = r.arg(i32, 9);
            sounds.options = &settings;
        } else if (r.is("open")) {
            if (screen) |s| s.deinit(gpa);
            var title: []const u8 = undefined;
            switch (r.arg(i32, 0)) {
                0 => {
                    options.* = .init(&parent, &settings);
                    screen = &options.base;
                },
                1 => {
                    video.* = .init(&parent, &settings);
                    screen = &video.base;
                },
                else => {
                    controls = .init(&parent, &settings);
                    screen = &controls.base;
                },
            }
            try screen.?.setWorldAndResolution(&game, r.arg(i32, 1), r.arg(i32, 2));
            title = switch (r.arg(i32, 0)) {
                0 => options.screen_title,
                1 => video.field_22107_a,
                else => controls.screen_title,
            };
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), title);
        } else if (r.is("count")) {
            try r.expect(i32, 0, @intCast(screen.?.control_list.items.len));
        } else if (r.is("button")) {
            try expectButton(r, screen.?.control_list.items[@intCast(r.arg(i32, 0))]);
        } else if (r.is("enabled")) {
            screen.?.control_list.items[@intCast(r.arg(i32, 0))].enabled = r.arg(bool, 1);
        } else if (r.is("click")) {
            shown = "none";
            try screen.?.mouseClicked(r.arg(i32, 0), r.arg(i32, 1), 0);
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), shown);
        } else if (r.is("release")) {
            try screen.?.mouseMovedOrUp(r.arg(i32, 0), r.arg(i32, 1), 0);
        } else if (r.is("key")) {
            shown = "none";
            try oop.virtual(Screen, "keyTyped", screen.?, .{ 'a', r.arg(i32, 0) });
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), shown);
        } else if (r.is("state")) {
            try expectState(r, &settings);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
