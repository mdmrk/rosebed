const GameSettings = @import("GameSettings.zig");

const Minecraft = @This();

running: bool = true,
game_settings: *GameSettings = undefined,
display_width: i32 = 0,
display_height: i32 = 0,
