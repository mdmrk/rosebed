const TileEntity = @import("../block/TileEntity.zig");
const World = @import("../world/World.zig");
const FontRenderer = @import("FontRenderer.zig");
const TileEntityRenderer = @import("TileEntityRenderer.zig");

const TileEntitySignRenderer = TileEntityRenderer.TileEntitySignRenderer;
const TileEntityMobSpawnerRenderer = TileEntityRenderer.TileEntityMobSpawnerRenderer;
const TileEntityRendererPiston = TileEntityRenderer.TileEntityRendererPiston;

const TileEntitySpecialRenderer = @This();

pub const Kind = enum {
    plain,
    tile_entity_sign_renderer,
    tile_entity_mob_spawner_renderer,
    tile_entity_renderer_piston,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => TileEntitySpecialRenderer,
            .tile_entity_sign_renderer => TileEntitySignRenderer,
            .tile_entity_mob_spawner_renderer => TileEntityMobSpawnerRenderer,
            .tile_entity_renderer_piston => TileEntityRendererPiston,
        };
    }
};

kind: Kind = .plain,
tile_entity_renderer: *TileEntityRenderer = undefined,

/// java: TileEntitySpecialRenderer.<init>()V
pub fn init(kind: Kind) TileEntitySpecialRenderer {
    return .{ .kind = kind };
}

/// java: TileEntitySpecialRenderer.renderTileEntityAt(LTileEntity;DDDF)V
pub fn renderTileEntityAt(_: *TileEntitySpecialRenderer, _: *TileEntity, _: f64, _: f64, _: f64, _: f32) void {
    unreachable;
}

/// java: TileEntitySpecialRenderer.bindTextureByName(Ljava/lang/String;)V
pub fn bindTextureByName(self: *TileEntitySpecialRenderer, var1: []const u8) void {
    const var2 = self.tile_entity_renderer.render_engine.?;
    var2.bindTexture(var2.getTexture(var1));
}

/// java: TileEntitySpecialRenderer.setTileEntityRenderer(LTileEntityRenderer;)V
pub fn setTileEntityRenderer(self: *TileEntitySpecialRenderer, var1: *TileEntityRenderer) void {
    self.tile_entity_renderer = var1;
}

/// java: TileEntitySpecialRenderer.func_31069_a(LWorld;)V
pub fn func_31069_a(_: *TileEntitySpecialRenderer, _: ?*World) void {}

/// java: TileEntitySpecialRenderer.getFontRenderer()LFontRenderer;
pub fn getFontRenderer(self: *const TileEntitySpecialRenderer) ?*FontRenderer {
    return self.tile_entity_renderer.getFontRenderer();
}
