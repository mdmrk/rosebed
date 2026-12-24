const GameSettings = @import("GameSettings.zig");
const SoundManager = @import("SoundManager.zig");
const TexturePackBase = @import("TexturePackBase.zig");

const Minecraft = @This();

running: bool = true,
game_settings: *GameSettings = undefined,
display_width: i32 = 0,
display_height: i32 = 0,
render_engine: RenderEngine = .{},
render_global: RenderGlobal = .{},
snd_manager: *SoundManager = undefined,

// TODO(port: RenderGlobal) only the call GameSettings makes is stubbed, counted for its parity test
pub const RenderGlobal = struct {
    load_renderers_calls: i32 = 0,

    pub fn loadRenderers(self: *RenderGlobal) void {
        self.load_renderers_calls += 1;
    }
};

// TODO(port: RenderEngine) only the calls the texture pack classes make are stubbed
pub const RenderEngine = struct {
    refresh_textures_calls: i32 = 0,

    pub fn refreshTextures(self: *RenderEngine) void {
        self.refresh_textures_calls += 1;
    }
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
