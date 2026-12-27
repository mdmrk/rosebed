const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const Settings = mc.GameSettings;
const EnumOptions = mc.EnumOptions;
const System = mc.SoundManager.SoundSystem;

const gpa = std.testing.allocator;
const io = std.testing.io;

var sounds: i32 = 0;
var refresh_calls: i32 = 0;

fn countRefresh(_: *mc.RenderEngine) void {
    refresh_calls += 1;
}

const engine_hooks: mc.RenderEngine.Hooks = .{ .refreshTextures = countRefresh };

var load_renderers_calls: i32 = 0;

fn countLoadRenderers(call: mc.Minecraft.RenderGlobal.Call) i32 {
    if (call == .load_renderers) load_renderers_calls += 1;
    return 0;
}

fn stop(_: *anyopaque, _: []const u8) void {
    sounds += 1;
}

fn setVolume(_: *anyopaque, _: []const u8, _: f32) void {
    sounds += 1;
}

const counting: System.VTable = blk: {
    var vtable = System.silent.vtable.*;
    vtable.stop = stop;
    vtable.setVolume = setVolume;
    break :blk vtable;
};

fn option(r: *const fixture.Record) EnumOptions {
    return EnumOptions.getEnumOptions(r.arg(i32, 0)).?;
}

// The string token `i` of a record, with its escapes undone.
fn expectText(r: *const fixture.Record, i: usize, actual: []const u8) !void {
    var expected: std.ArrayList(u8) = .empty;
    defer expected.deinit(gpa);
    const raw = r.ret([]const u8, i);
    var k: usize = 0;
    while (k < raw.len) : (k += 1) {
        var c = raw[k];
        if (c == '\\') {
            k += 1;
            c = switch (raw[k]) {
                'n' => '\n',
                't' => '\t',
                else => raw[k],
            };
        }
        try expected.append(gpa, c);
    }
    try std.testing.expectEqualStrings(expected.items, actual);
}

fn expectFile(r: *const fixture.Record, i: usize, dir: std.Io.Dir) !void {
    const text = try dir.readFileAlloc(io, "options.txt", gpa, .unlimited);
    defer gpa.free(text);
    try expectText(r, i, text);
}

fn bytes(r: *const fixture.Record, buf: []u8) []u8 {
    var ints: [2048]i32 = undefined;
    const parsed = fixture.parseArray(i32, r.args[0], &ints);
    for (parsed, buf[0..parsed.len]) |v, *b| b.* = @truncate(@as(u32, @bitCast(v)));
    return buf[0..parsed.len];
}

test "options are read, written, shown and changed as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var root_buf: [std.fs.max_path_bytes]u8 = undefined;
    const root = try std.fmt.bufPrint(&root_buf, ".zig-cache/tmp/{s}", .{tmp.sub_path});

    mc.SoundManager.loaded = true;
    mc.SoundManager.snd_system = .{ .ptr = undefined, .vtable = &counting };
    defer {
        mc.SoundManager.loaded = false;
        mc.SoundManager.snd_system = null;
    }
    var manager: mc.SoundManager = .init(gpa);
    defer manager.deinit();
    var game: mc.Minecraft = .{ .snd_manager = &manager };
    game.render_engine.hooks = &engine_hooks;
    refresh_calls = 0;
    load_renderers_calls = 0;
    mc.Minecraft.RenderGlobal.sink = countLoadRenderers;
    defer mc.Minecraft.RenderGlobal.sink = null;

    var menu: Settings = .initEmpty();
    var changed: ?Settings = null;
    defer if (changed) |*s| s.deinit();

    var it = fixture.iter(@embedFile("fixtures/GameSettings.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("option")) {
            const o = EnumOptions.valueOf(r.arg([]const u8, 0)).?;
            try r.expect(i32, 0, o.returnEnumOrdinal());
            try r.expect(bool, 1, o.getEnumFloat());
            try r.expect(bool, 2, o.getEnumBoolean());
            try r.expect([]const u8, 3, o.getEnumString());
            try r.expect(i32, 4, @backingInt(o));
        } else if (r.is("getEnumOptions")) {
            const o = EnumOptions.getEnumOptions(r.arg(i32, 0));
            try r.expect(i32, 0, if (o) |v| v.returnEnumOrdinal() else -1);
        } else if (r.is("mapping")) {
            var buf: [32]i32 = undefined;
            try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &buf), &mc.EnumOptionsMappingHelper.enumOptionsMappingHelperArray);
        } else if (r.is("defaults")) {
            var plain: Settings = .initEmpty();
            plain.gpa = gpa;
            plain.io = io;
            plain.options_file = try std.fs.path.join(gpa, &.{ root, "options.txt" });
            defer plain.deinit();
            plain.saveOptions();
            try expectFile(r, 0, tmp.dir);
        } else if (r.is("describe")) {
            try expectText(r, 0, menu.getKeyBindingDescription(r.arg(i32, 0)));
            try expectText(r, 1, menu.getOptionDisplayString(r.arg(i32, 0)).?);
        } else if (r.is("missing")) {
            tmp.dir.deleteFile(io, "options.txt") catch {};
            var s: Settings = try .init(gpa, io, &game, root);
            defer s.deinit();
            const exists = if (tmp.dir.access(io, "options.txt", .{})) |_| true else |_| false;
            try r.expect(bool, 0, exists);
            s.saveOptions();
            try expectFile(r, 1, tmp.dir);
        } else if (r.is("load")) {
            var buf: [2048]u8 = undefined;
            try tmp.dir.writeFile(io, .{ .sub_path = "options.txt", .data = bytes(r, &buf) });
            var s: Settings = try .init(gpa, io, &game, root);
            defer s.deinit();
            s.saveOptions();
            try expectFile(r, 0, tmp.dir);
        } else if (r.is("parseFloat")) {
            var buf: [256]u8 = undefined;
            const text = bytes(r, &buf);
            // parseFloat is private: it is reached through the line it parses.
            if (std.mem.indexOfAny(u8, text, ":\r\n") != null) {
                if (java.FloatingDecimal.parseFloat(text)) |v| {
                    try r.expect(bool, 0, true);
                    try r.expect(f32, 1, v);
                } else |_| try r.expect(bool, 0, false);
                continue;
            }
            const line = try std.mem.concat(gpa, u8, &.{ "music:", text });
            defer gpa.free(line);
            try tmp.dir.writeFile(io, .{ .sub_path = "options.txt", .data = line });
            // A rejected value leaves the marker; an empty one has no second part either.
            var s: Settings = .initEmpty();
            s.gpa = gpa;
            s.io = io;
            s.music_volume = -12345.0;
            s.options_file = try std.fs.path.join(gpa, &.{ root, "options.txt" });
            defer s.deinit();
            s.loadOptions();
            const ok = s.music_volume != -12345.0;
            try r.expect(bool, 0, ok);
            if (ok) try r.expect(f32, 1, s.music_volume);
        } else if (r.is("volumes")) {
            menu.music_volume = r.arg(f32, 0);
            menu.sound_volume = r.arg(f32, 0);
            menu.mouse_sensitivity = r.arg(f32, 0);
        } else if (r.is("ints")) {
            const i = r.arg(i32, 0);
            menu.render_distance = i;
            menu.difficulty = i;
            menu.gui_scale = i;
            menu.limit_framerate = i;
            menu.fancy_graphics = (i & 1) == 0;
            menu.invert_mouse = (i & 1) == 0;
            menu.view_bobbing = (i & 2) == 0;
            menu.anaglyph = (i & 1) != 0;
            menu.advanced_opengl = (i & 2) != 0;
            menu.ambient_occlusion = i > 1;
        } else if (r.is("getKeyBinding")) {
            const o = option(r);
            if (menu.getKeyBinding(gpa, o)) |text| {
                defer gpa.free(text);
                try expectText(r, 0, text);
            } else |err| switch (err) {
                error.ArrayIndexOutOfBounds => try expectText(r, 0, "throws"),
                else => return err,
            }
            try r.expect(f32, 1, menu.getOptionFloatValue(o));
            try r.expect(bool, 2, menu.getOptionOrdinalValue(o));
        } else if (r.is("setOptionValue")) {
            if (changed == null) {
                tmp.dir.deleteFile(io, "options.txt") catch {};
                changed = try .init(gpa, io, &game, root);
                sounds = 0;
            }
            try changed.?.setOptionValue(option(r), r.arg(i32, 1));
            try r.expect(i32, 0, load_renderers_calls);
            try r.expect(i32, 1, refresh_calls);
            try expectFile(r, 2, tmp.dir);
        } else if (r.is("setOptionFloatValue")) {
            manager.options = &changed.?;
            try changed.?.setOptionFloatValue(option(r), r.arg(f32, 1));
            try r.expect(i32, 0, sounds);
            changed.?.saveOptions();
            try expectFile(r, 1, tmp.dir);
        } else if (r.is("setKeyBinding")) {
            changed.?.setKeyBinding(r.arg(i32, 0), r.arg(i32, 1));
            try expectText(r, 0, changed.?.getOptionDisplayString(r.arg(i32, 0)) orelse "null");
            try expectFile(r, 1, tmp.dir);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
