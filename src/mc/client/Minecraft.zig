const GameSettings = @import("GameSettings.zig");
const TexturePackBase = @import("TexturePackBase.zig");

const Minecraft = @This();

running: bool = true,
game_settings: *GameSettings = undefined,
display_width: i32 = 0,
display_height: i32 = 0,
render_engine: RenderEngine = .{},

// TODO(port: RenderEngine) only the calls the texture pack classes make are stubbed
pub const RenderEngine = struct {
    pub fn deleteTexture(_: *RenderEngine, _: i32) void {}
    pub fn allocateAndSetupTexture(_: *RenderEngine, thumbnail: ?TexturePackBase.Thumbnail) i32 {
        _ = thumbnail;
        return 0;
    }
    pub fn bindTexture(_: *RenderEngine, _: i32) void {}
    pub fn getTexture(_: *RenderEngine, _: []const u8) i32 {
        return 0;
    }
};
