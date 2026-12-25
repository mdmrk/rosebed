const java = @import("java");

const RenderEngine = @import("RenderEngine.zig");

const GL11 = RenderEngine.GL11;
const int = java.int;

const TextureFX = @This();

pub const Kind = enum {
    plain,
    TextureCompassFX,
    TextureFlamesFX,
    TextureLavaFX,
    TextureLavaFlowFX,
    TexturePortalFX,
    TextureWatchFX,
    TextureWaterFX,
    TextureWaterFlowFX,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => TextureFX,
            .TextureCompassFX => @import("TextureCompassFX.zig"),
            .TextureFlamesFX => @import("TextureFlamesFX.zig"),
            .TextureLavaFX => @import("TextureLavaFX.zig"),
            .TextureLavaFlowFX => @import("TextureLavaFlowFX.zig"),
            .TexturePortalFX => @import("TexturePortalFX.zig"),
            .TextureWatchFX => @import("TextureWatchFX.zig"),
            .TextureWaterFX => @import("TextureWaterFX.zig"),
            .TextureWaterFlowFX => @import("TextureWaterFlowFX.zig"),
        };
    }
};

kind: Kind = .plain,
image_data: [1024]u8 = @splat(0),
icon_index: i32,
anaglyph_enabled: bool = false,
texture_id: i32 = 0,
tile_size: i32 = 1,
tile_image: i32 = 0,

/// java: TextureFX.<init>(I)V
pub fn init(icon_index: i32) TextureFX {
    return .{ .icon_index = icon_index };
}

/// java: TextureFX.onTick()V
pub fn onTick(_: *TextureFX) void {}

/// java: TextureFX.bindImage(LRenderEngine;)V
pub fn bindImage(self: *TextureFX, engine: *RenderEngine) void {
    if (self.tile_image == 0) {
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, engine.getTexture("/terrain.png"));
    } else if (self.tile_image == 1) {
        GL11.glBindTexture(GL11.GL_TEXTURE_2D, engine.getTexture("/gui/items.png"));
    }
}

// The grey mix every subclass repeats inline when anaglyph is on.
pub fn anaglyph(r: i32, g: i32, b: i32) [3]i32 {
    return .{
        int.idiv(r *% 30 +% g *% 59 +% b *% 11, 100),
        int.idiv(r *% 30 +% g *% 70, 100),
        int.idiv(r *% 30 +% b *% 70, 100),
    };
}

// The four `(byte)` stores of one pixel.
pub fn setPixel(self: *TextureFX, pixel: i32, r: i32, g: i32, b: i32, a: i32) void {
    const at: usize = @intCast(pixel *% 4);
    for (self.image_data[at..][0..4], [4]i32{ r, g, b, a }) |*byte, value| byte.* = @bitCast(int.i2b(value));
}
