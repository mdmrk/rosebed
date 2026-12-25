const std = @import("std");

const java = @import("java");

const oop = java.oop;

const TileEntity = @import("../block/TileEntity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const World = @import("../world/World.zig");
const FontRenderer = @import("FontRenderer.zig");
const Render = @import("Render.zig");
const RenderEngine = @import("RenderEngine.zig");
const TileEntitySpecialRenderer = @import("TileEntitySpecialRenderer.zig");

const GL11 = Render.GL11;

const TileEntityRenderer = @This();

// Stands in for the drawing of the renderers that are not ported; a test listens here.
pub var stub_hook: ?*const fn (*TileEntitySpecialRenderer, *TileEntity, f64, f64, f64, f32) void = null;

fn stubRender(renderer: *TileEntitySpecialRenderer, tile: *TileEntity, x: f64, y: f64, z: f64, partial: f32) void {
    const f = stub_hook orelse @panic("TODO(port: render-7)");
    f(renderer, tile, x, y, z, partial);
}

// TODO(port: render-7)
pub const TileEntitySignRenderer = struct {
    pub const Base = TileEntitySpecialRenderer;

    base: TileEntitySpecialRenderer = .{ .kind = .tile_entity_sign_renderer },

    pub fn renderTileEntityAt(self: *TileEntitySignRenderer, tile: *TileEntity, x: f64, y: f64, z: f64, partial: f32) void {
        stubRender(&self.base, tile, x, y, z, partial);
    }
};

// TODO(port: render-7)
pub const TileEntityMobSpawnerRenderer = struct {
    pub const Base = TileEntitySpecialRenderer;

    base: TileEntitySpecialRenderer = .{ .kind = .tile_entity_mob_spawner_renderer },

    pub fn renderTileEntityAt(self: *TileEntityMobSpawnerRenderer, tile: *TileEntity, x: f64, y: f64, z: f64, partial: f32) void {
        stubRender(&self.base, tile, x, y, z, partial);
    }
};

// TODO(port: render-7) its func_31069_a makes a RenderBlocks for the world
pub const TileEntityRendererPiston = struct {
    pub const Base = TileEntitySpecialRenderer;

    base: TileEntitySpecialRenderer = .{ .kind = .tile_entity_renderer_piston },

    pub fn renderTileEntityAt(self: *TileEntityRendererPiston, tile: *TileEntity, x: f64, y: f64, z: f64, partial: f32) void {
        stubRender(&self.base, tile, x, y, z, partial);
    }
};

// Every TileEntity subclass extends TileEntity itself, which is what getSuperclass answers.
comptime {
    for (std.enums.values(TileEntity.Kind)) |k| {
        const T = k.Type();
        if (T != TileEntity) std.debug.assert(T.Base == TileEntity);
    }
}

pub var instance: TileEntityRenderer = .{};
var initialized: bool = false;

pub var static_player_x: f64 = 0;
pub var static_player_y: f64 = 0;
pub var static_player_z: f64 = 0;

special_renderer_map: std.enums.EnumArray(TileEntity.Kind, ?*TileEntitySpecialRenderer) = .initFill(null),
sign_renderer: TileEntitySignRenderer = .{},
mob_spawner_renderer: TileEntityMobSpawnerRenderer = .{},
piston_renderer: TileEntityRendererPiston = .{},
font_renderer: ?*FontRenderer = null,
render_engine: ?*RenderEngine = null,
world_obj: ?*World = null,
entity_living_player: ?*EntityLiving = null,
player_yaw: f32 = 0,
player_pitch: f32 = 0,
player_x: f64 = 0,
player_y: f64 = 0,
player_z: f64 = 0,

/// java: TileEntityRenderer.<clinit>()V
pub fn clinit() void {
    if (initialized) return;
    initialized = true;
    instance.init();
}

/// java: TileEntityRenderer.<init>()V
pub fn init(self: *TileEntityRenderer) void {
    self.* = .{};
    self.special_renderer_map.set(.sign, &self.sign_renderer.base);
    self.special_renderer_map.set(.mob_spawner, &self.mob_spawner_renderer.base);
    self.special_renderer_map.set(.piston, &self.piston_renderer.base);

    for (self.special_renderer_map.values) |value| {
        if (value) |var2| var2.setTileEntityRenderer(self);
    }
}

/// java: TileEntityRenderer.getSpecialRendererForClass(Ljava/lang/Class;)LTileEntitySpecialRenderer;
pub fn getSpecialRendererForClass(self: *TileEntityRenderer, var1: TileEntity.Kind) ?*TileEntitySpecialRenderer {
    var var2 = self.special_renderer_map.get(var1);
    if (var2 == null and var1 != .tile_entity) {
        var2 = self.getSpecialRendererForClass(.tile_entity);
        self.special_renderer_map.set(var1, var2);
    }

    return var2;
}

/// java: TileEntityRenderer.hasSpecialRenderer(LTileEntity;)Z
pub fn hasSpecialRenderer(self: *TileEntityRenderer, var1: ?*const TileEntity) bool {
    return self.getSpecialRendererForEntity(var1) != null;
}

/// java: TileEntityRenderer.getSpecialRendererForEntity(LTileEntity;)LTileEntitySpecialRenderer;
pub fn getSpecialRendererForEntity(self: *TileEntityRenderer, var1: ?*const TileEntity) ?*TileEntitySpecialRenderer {
    return if (var1) |tile| self.getSpecialRendererForClass(tile.kind) else null;
}

/// java: TileEntityRenderer.cacheActiveRenderInfo(LWorld;LRenderEngine;LFontRenderer;LEntityLiving;F)V
pub fn cacheActiveRenderInfo(self: *TileEntityRenderer, var1: ?*World, var2: ?*RenderEngine, var3: ?*FontRenderer, var4: *EntityLiving, var5: f32) void {
    if (self.world_obj != var1) {
        self.func_31072_a(var1);
    }

    self.render_engine = var2;
    self.entity_living_player = var4;
    self.font_renderer = var3;
    const e = &var4.base;
    self.player_yaw = e.prev_rotation_yaw + (e.rotation_yaw - e.prev_rotation_yaw) * var5;
    self.player_pitch = e.prev_rotation_pitch + (e.rotation_pitch - e.prev_rotation_pitch) * var5;
    self.player_x = e.last_tick_pos_x + (e.pos_x - e.last_tick_pos_x) * @as(f64, var5);
    self.player_y = e.last_tick_pos_y + (e.pos_y - e.last_tick_pos_y) * @as(f64, var5);
    self.player_z = e.last_tick_pos_z + (e.pos_z - e.last_tick_pos_z) * @as(f64, var5);
}

/// java: TileEntityRenderer.renderTileEntity(LTileEntity;F)V
pub fn renderTileEntity(self: *TileEntityRenderer, var1: *TileEntity, var2: f32) void {
    if (var1.getDistanceFrom(self.player_x, self.player_y, self.player_z) < 4096.0) {
        const var3 = self.world_obj.?.getLightBrightness(var1.x_coord, var1.y_coord, var1.z_coord);
        GL11.glColor3f(var3, var3, var3);
        self.renderTileEntityAt(var1, @as(f64, @floatFromInt(var1.x_coord)) - static_player_x, @as(f64, @floatFromInt(var1.y_coord)) - static_player_y, @as(f64, @floatFromInt(var1.z_coord)) - static_player_z, var2);
    }
}

/// java: TileEntityRenderer.renderTileEntityAt(LTileEntity;DDDF)V
pub fn renderTileEntityAt(self: *TileEntityRenderer, var1: *TileEntity, var2: f64, var4: f64, var6: f64, var8: f32) void {
    if (self.getSpecialRendererForEntity(var1)) |var9| {
        oop.virtual(TileEntitySpecialRenderer, "renderTileEntityAt", var9, .{ var1, var2, var4, var6, var8 });
    }
}

/// java: TileEntityRenderer.func_31072_a(LWorld;)V
pub fn func_31072_a(self: *TileEntityRenderer, var1: ?*World) void {
    self.world_obj = var1;

    for (self.special_renderer_map.values) |value| {
        if (value) |var3| oop.virtual(TileEntitySpecialRenderer, "func_31069_a", var3, .{var1});
    }
}

/// java: TileEntityRenderer.getFontRenderer()LFontRenderer;
pub fn getFontRenderer(self: *const TileEntityRenderer) ?*FontRenderer {
    return self.font_renderer;
}
