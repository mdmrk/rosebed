const std = @import("std");

const java = @import("java");

const keyName = @import("../stats/StatStringFormatKeyInv.zig").keyName;
const StatCollector = @import("../misc/StatCollector.zig");
const StringTranslate = @import("../misc/StringTranslate.zig");
const EnumOptions = @import("EnumOptions.zig").EnumOptions;
const EnumOptionsMappingHelper = @import("EnumOptionsMappingHelper.zig");
const KeyBinding = @import("KeyBinding.zig");
const Minecraft = @import("Minecraft.zig");

const GameSettings = @This();

/// java: GameSettings.<clinit>()V
const RENDER_DISTANCES = [_][]const u8{ "options.renderDistance.far", "options.renderDistance.normal", "options.renderDistance.short", "options.renderDistance.tiny" };
const DIFFICULTIES = [_][]const u8{ "options.difficulty.peaceful", "options.difficulty.easy", "options.difficulty.normal", "options.difficulty.hard" };
const GUISCALES = [_][]const u8{ "options.guiScale.auto", "options.guiScale.small", "options.guiScale.normal", "options.guiScale.large" };
const LIMIT_FRAMERATES = [_][]const u8{ "performance.max", "performance.balanced", "performance.powersaver" };

music_volume: f32 = 1.0,
sound_volume: f32 = 1.0,
mouse_sensitivity: f32 = 0.5,
invert_mouse: bool = false,
render_distance: i32 = 0,
view_bobbing: bool = true,
anaglyph: bool = false,
advanced_opengl: bool = false,
limit_framerate: i32 = 1,
fancy_graphics: bool = true,
ambient_occlusion: bool = true,
skin: []const u8 = "Default",
key_bind_forward: KeyBinding = .init("key.forward", 17),
key_bind_left: KeyBinding = .init("key.left", 30),
key_bind_back: KeyBinding = .init("key.back", 31),
key_bind_right: KeyBinding = .init("key.right", 32),
key_bind_jump: KeyBinding = .init("key.jump", 57),
key_bind_inventory: KeyBinding = .init("key.inventory", 18),
key_bind_drop: KeyBinding = .init("key.drop", 16),
key_bind_chat: KeyBinding = .init("key.chat", 20),
key_bind_toggle_fog: KeyBinding = .init("key.fog", 33),
key_bind_sneak: KeyBinding = .init("key.sneak", 42),
mc: ?*Minecraft = null,
/// null is Java's `optionsFile` left unset by the no-argument constructor.
options_file: ?[]const u8 = null,
difficulty: i32 = 2,
hide_gui: bool = false,
third_person_view: bool = false,
show_debug_info: bool = false,
last_server: []const u8 = "",
field_22275_c: bool = false,
smooth_camera: bool = false,
field_22273_e: bool = false,
field_22272_f: f32 = 1.0,
field_22271_g: f32 = 1.0,
gui_scale: i32 = 0,
gpa: std.mem.Allocator = undefined,
io: std.Io = undefined,
/// The strings read from options.txt, which `skin` and `last_server` may point into.
loaded_strings: std.ArrayList([]u8) = .empty,

/// java: GameSettings.<init>(LMinecraft;Ljava/io/File;)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, mc: *Minecraft, dir: []const u8) std.mem.Allocator.Error!GameSettings {
    var self: GameSettings = .{ .gpa = gpa, .io = io };
    self.mc = mc;
    self.options_file = try std.fs.path.join(gpa, &.{ dir, "options.txt" });
    self.loadOptions();
    return self;
}

/// java: GameSettings.<init>()V
pub fn initEmpty() GameSettings {
    return .{};
}

pub fn deinit(self: *GameSettings) void {
    if (self.options_file) |path| self.gpa.free(path);
    for (self.loaded_strings.items) |s| self.gpa.free(s);
    self.loaded_strings.deinit(self.gpa);
}

/// Java's `keyBindings` array, in its order.
pub fn keyBindings(self: *GameSettings) [10]*KeyBinding {
    return .{ &self.key_bind_forward, &self.key_bind_left, &self.key_bind_back, &self.key_bind_right, &self.key_bind_jump, &self.key_bind_sneak, &self.key_bind_drop, &self.key_bind_inventory, &self.key_bind_chat, &self.key_bind_toggle_fog };
}

/// java: GameSettings.getKeyBindingDescription(I)Ljava/lang/String;
pub fn getKeyBindingDescription(self: *GameSettings, index: i32) []const u8 {
    const translate = StringTranslate.getInstance();
    return translate.translateKey(self.keyBindings()[@intCast(index)].key_description);
}

/// java: GameSettings.getOptionDisplayString(I)Ljava/lang/String;
pub fn getOptionDisplayString(self: *GameSettings, index: i32) ?[]const u8 {
    return keyName(self.keyBindings()[@intCast(index)].key_code);
}

/// java: GameSettings.setKeyBinding(II)V
pub fn setKeyBinding(self: *GameSettings, index: i32, key_code: i32) void {
    self.keyBindings()[@intCast(index)].key_code = key_code;
    self.saveOptions();
}

/// java: GameSettings.setOptionFloatValue(LEnumOptions;F)V
pub fn setOptionFloatValue(self: *GameSettings, option: EnumOptions, value: f32) error{NullPointer}!void {
    if (option == .MUSIC) {
        self.music_volume = value;
        try self.mc.?.snd_manager.onSoundOptionsChanged();
    }

    if (option == .SOUND) {
        self.sound_volume = value;
        try self.mc.?.snd_manager.onSoundOptionsChanged();
    }

    if (option == .SENSITIVITY) {
        self.mouse_sensitivity = value;
    }
}

/// java: GameSettings.setOptionValue(LEnumOptions;I)V
pub fn setOptionValue(self: *GameSettings, option: EnumOptions, step: i32) !void {
    if (option == .INVERT_MOUSE) {
        self.invert_mouse = !self.invert_mouse;
    }

    if (option == .RENDER_DISTANCE) {
        self.render_distance = (self.render_distance +% step) & 3;
    }

    if (option == .GUI_SCALE) {
        self.gui_scale = (self.gui_scale +% step) & 3;
    }

    if (option == .VIEW_BOBBING) {
        self.view_bobbing = !self.view_bobbing;
    }

    if (option == .ADVANCED_OPENGL) {
        self.advanced_opengl = !self.advanced_opengl;
        self.mc.?.render_global.loadRenderers();
    }

    if (option == .ANAGLYPH) {
        self.anaglyph = !self.anaglyph;
        try self.mc.?.render_engine.refreshTextures();
    }

    if (option == .FRAMERATE_LIMIT) {
        self.limit_framerate = java.int.irem(self.limit_framerate +% step +% 3, 3);
    }

    if (option == .DIFFICULTY) {
        self.difficulty = (self.difficulty +% step) & 3;
    }

    if (option == .GRAPHICS) {
        self.fancy_graphics = !self.fancy_graphics;
        self.mc.?.render_global.loadRenderers();
    }

    if (option == .AMBIENT_OCCLUSION) {
        self.ambient_occlusion = !self.ambient_occlusion;
        self.mc.?.render_global.loadRenderers();
    }

    self.saveOptions();
}

/// java: GameSettings.getOptionFloatValue(LEnumOptions;)F
pub fn getOptionFloatValue(self: *const GameSettings, option: EnumOptions) f32 {
    return if (option == .MUSIC) self.music_volume else if (option == .SOUND) self.sound_volume else if (option == .SENSITIVITY) self.mouse_sensitivity else 0.0;
}

/// java: GameSettings.getOptionOrdinalValue(LEnumOptions;)Z
pub fn getOptionOrdinalValue(self: *const GameSettings, option: EnumOptions) bool {
    return switch (EnumOptionsMappingHelper.enumOptionsMappingHelperArray[@intCast(@backingInt(option))]) {
        1 => self.invert_mouse,
        2 => self.view_bobbing,
        3 => self.anaglyph,
        4 => self.advanced_opengl,
        5 => self.ambient_occlusion,
        else => false,
    };
}

// An index read from options.txt may be outside the table: Java throws there.
fn entry(table: []const []const u8, index: i32) error{ArrayIndexOutOfBounds}![]const u8 {
    if (index < 0 or index >= table.len) return error.ArrayIndexOutOfBounds;
    return table[@intCast(index)];
}

/// java: GameSettings.getKeyBinding(LEnumOptions;)Ljava/lang/String;
pub fn getKeyBinding(self: *const GameSettings, gpa: std.mem.Allocator, option: EnumOptions) error{ ArrayIndexOutOfBounds, OutOfMemory }![]u8 {
    const translate = StringTranslate.getInstance();
    const name = translate.translateKey(option.getEnumString());
    var value: []const u8 = "";
    if (option.getEnumFloat()) {
        const v = self.getOptionFloatValue(option);
        if (option == .SENSITIVITY) {
            if (v == 0.0) {
                value = translate.translateKey("options.sensitivity.min");
            } else if (v == 1.0) {
                value = translate.translateKey("options.sensitivity.max");
            } else return std.fmt.allocPrint(gpa, "{s}: {d}%", .{ name, java.int.f2i(v * 200.0) });
        } else if (v == 0.0) {
            value = translate.translateKey("options.off");
        } else return std.fmt.allocPrint(gpa, "{s}: {d}%", .{ name, java.int.f2i(v * 100.0) });
    } else if (option.getEnumBoolean()) {
        value = translate.translateKey(if (self.getOptionOrdinalValue(option)) "options.on" else "options.off");
    } else if (option == .RENDER_DISTANCE) {
        value = translate.translateKey(try entry(&RENDER_DISTANCES, self.render_distance));
    } else if (option == .DIFFICULTY) {
        value = translate.translateKey(try entry(&DIFFICULTIES, self.difficulty));
    } else if (option == .GUI_SCALE) {
        value = translate.translateKey(try entry(&GUISCALES, self.gui_scale));
    } else if (option == .FRAMERATE_LIMIT) {
        value = StatCollector.translateToLocal(try entry(&LIMIT_FRAMERATES, self.limit_framerate));
    } else if (option == .GRAPHICS) {
        value = translate.translateKey(if (self.fancy_graphics) "options.graphics.fancy" else "options.graphics.fast");
    }
    return std.fmt.allocPrint(gpa, "{s}: {s}", .{ name, value });
}

/// java: GameSettings.loadOptions()V
pub fn loadOptions(self: *GameSettings) void {
    const path = self.options_file orelse {
        std.log.warn("Failed to load options", .{});
        return;
    };
    const text = std.Io.Dir.cwd().readFileAlloc(self.io, path, self.gpa, .unlimited) catch |err| {
        if (err != error.FileNotFound) std.log.warn("Failed to load options: {t}", .{err});
        return;
    };
    defer self.gpa.free(text);

    // BufferedReader.readLine: \n, \r or \r\n ends a line, and the last one needs no end.
    var rest: []const u8 = text;
    while (rest.len > 0) {
        const end = std.mem.indexOfAny(u8, rest, "\r\n") orelse rest.len;
        const line = rest[0..end];
        var next = @min(end + 1, rest.len);
        if (end < rest.len and rest[end] == '\r' and next < rest.len and rest[next] == '\n') next += 1;
        rest = rest[next..];

        self.loadLine(line) catch std.log.warn("Skipping bad option: {s}", .{line});
    }
}

// The body of the inner try block of loadOptions.
fn loadLine(self: *GameSettings, line: []const u8) !void {
    // String.split(":") drops the trailing empty strings, but keeps the input when nothing matches.
    var parts: [3][]const u8 = undefined;
    var count: usize = 0;
    var length: usize = 0;
    var split = std.mem.splitScalar(u8, line, ':');
    while (split.next()) |part| : (count += 1) {
        if (count < parts.len) parts[count] = part;
        if (part.len > 0) length = count + 1;
    }
    if (line.len == 0) {
        length = 1;
    }
    if (length == 0) return error.ArrayIndexOutOfBounds;
    const var3: []const []const u8 = parts[0..@min(length, parts.len)];

    if (is(var3, "music")) self.music_volume = try parseFloat(try second(var3));
    if (is(var3, "sound")) self.sound_volume = try parseFloat(try second(var3));
    if (is(var3, "mouseSensitivity")) self.mouse_sensitivity = try parseFloat(try second(var3));
    if (is(var3, "invertYMouse")) self.invert_mouse = isTrue(try second(var3));
    if (is(var3, "viewDistance")) self.render_distance = try java.int.parseInt(try second(var3));
    if (is(var3, "guiScale")) self.gui_scale = try java.int.parseInt(try second(var3));
    if (is(var3, "bobView")) self.view_bobbing = isTrue(try second(var3));
    if (is(var3, "anaglyph3d")) self.anaglyph = isTrue(try second(var3));
    if (is(var3, "advancedOpengl")) self.advanced_opengl = isTrue(try second(var3));
    if (is(var3, "fpsLimit")) self.limit_framerate = try java.int.parseInt(try second(var3));
    if (is(var3, "difficulty")) self.difficulty = try java.int.parseInt(try second(var3));
    if (is(var3, "fancyGraphics")) self.fancy_graphics = isTrue(try second(var3));
    if (is(var3, "ao")) self.ambient_occlusion = isTrue(try second(var3));
    if (is(var3, "skin")) self.skin = try self.keep(try second(var3));
    if (is(var3, "lastServer") and var3.len >= 2) self.last_server = try self.keep(var3[1]);

    for (self.keyBindings()) |binding| {
        if (std.mem.startsWith(u8, var3[0], "key_") and std.mem.eql(u8, var3[0][4..], binding.key_description)) {
            binding.key_code = try java.int.parseInt(try second(var3));
        }
    }
}

fn is(parts: []const []const u8, name: []const u8) bool {
    return std.mem.eql(u8, parts[0], name);
}

fn second(parts: []const []const u8) error{ArrayIndexOutOfBounds}![]const u8 {
    if (parts.len < 2) return error.ArrayIndexOutOfBounds;
    return parts[1];
}

fn isTrue(s: []const u8) bool {
    return std.mem.eql(u8, s, "true");
}

fn keep(self: *GameSettings, s: []const u8) std.mem.Allocator.Error![]const u8 {
    try self.loaded_strings.ensureUnusedCapacity(self.gpa, 1);
    const copy = try self.gpa.dupe(u8, s);
    self.loaded_strings.appendAssumeCapacity(copy);
    return copy;
}

/// java: GameSettings.parseFloat(Ljava/lang/String;)F
fn parseFloat(s: []const u8) error{NumberFormat}!f32 {
    return if (isTrue(s)) 1.0 else if (std.mem.eql(u8, s, "false")) 0.0 else java.FloatingDecimal.parseFloat(s);
}

/// java: GameSettings.saveOptions()V
pub fn saveOptions(self: *GameSettings) void {
    self.writeOptions() catch |err| std.log.warn("Failed to save options: {t}", .{err});
}

fn writeOptions(self: *GameSettings) !void {
    const path = self.options_file orelse return error.NullPointer;
    var out: std.Io.Writer.Allocating = .init(self.gpa);
    defer out.deinit();
    const w = &out.writer;

    try self.writeFloat(w, "music", self.music_volume);
    try self.writeFloat(w, "sound", self.sound_volume);
    try w.print("invertYMouse:{}\n", .{self.invert_mouse});
    try self.writeFloat(w, "mouseSensitivity", self.mouse_sensitivity);
    try w.print("viewDistance:{d}\n", .{self.render_distance});
    try w.print("guiScale:{d}\n", .{self.gui_scale});
    try w.print("bobView:{}\n", .{self.view_bobbing});
    try w.print("anaglyph3d:{}\n", .{self.anaglyph});
    try w.print("advancedOpengl:{}\n", .{self.advanced_opengl});
    try w.print("fpsLimit:{d}\n", .{self.limit_framerate});
    try w.print("difficulty:{d}\n", .{self.difficulty});
    try w.print("fancyGraphics:{}\n", .{self.fancy_graphics});
    try w.print("ao:{}\n", .{self.ambient_occlusion});
    try w.print("skin:{s}\n", .{self.skin});
    try w.print("lastServer:{s}\n", .{self.last_server});

    for (self.keyBindings()) |binding| {
        try w.print("key_{s}:{d}\n", .{ binding.key_description, binding.key_code });
    }

    try std.Io.Dir.cwd().writeFile(self.io, .{ .sub_path = path, .data = out.written() });
}

fn writeFloat(self: *const GameSettings, w: *std.Io.Writer, name: []const u8, v: f32) !void {
    const text = try java.FloatingDecimal.toString(self.gpa, v);
    defer self.gpa.free(text);
    try w.print("{s}:{s}\n", .{ name, text });
}
