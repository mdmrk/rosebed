const KeyBinding = @import("KeyBinding.zig");

const GameSettings = @This();

music_volume: f32 = 1.0,
sound_volume: f32 = 1.0,
key_bind_forward: KeyBinding = .{},
key_bind_back: KeyBinding = .{},
key_bind_left: KeyBinding = .{},
key_bind_right: KeyBinding = .{},
key_bind_jump: KeyBinding = .{},
key_bind_sneak: KeyBinding = .{},
key_bind_inventory: KeyBinding = .{},
gui_scale: i32 = 0,
skin: []const u8 = "Default",

// TODO(port: options) saveOptions writes options.txt once that unit is ported
pub fn saveOptions(_: *GameSettings) void {}
