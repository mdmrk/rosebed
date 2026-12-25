const java = @import("java");

const oop = java.oop;

const Block = @import("../block/Block.zig");
const Entity = @import("../entity/Entity.zig");
const EntityFallingSand = @import("../entity/EntityFallingSand.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Render = @import("Render.zig");
const RenderBlocks = @import("RenderBlocks.zig");

const GL11 = Render.GL11;

const RenderFallingSand = @This();

pub const Base = Render;

base: Render,
field_197_d: RenderBlocks,

/// java: RenderFallingSand.<init>()V
pub fn init() RenderFallingSand {
    var self: RenderFallingSand = .{ .base = .init(), .field_197_d = .initEmpty() };
    self.base.kind = .render_falling_sand;
    self.base.shadow_size = 0.5;
    return self;
}

/// java: RenderFallingSand.doRenderFallingSand(LEntityFallingSand;DDDFF)V
pub fn doRenderFallingSand(self: *RenderFallingSand, var1: *EntityFallingSand, var2: f64, var4: f64, var6: f64, _: f32, _: f32) void {
    GL11.glPushMatrix();
    GL11.glTranslatef(@floatCast(var2), @floatCast(var4), @floatCast(var6));
    self.base.loadTexture("/terrain.png");
    const var10 = Block.blocksList[@intCast(var1.block_id)].?;
    const var11 = var1.getWorld().?;
    GL11.glDisable(GL11.GL_LIGHTING);
    const e = &var1.base;
    self.field_197_d.renderBlockFallingSand(var10, var11, MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y), MathHelper.floorDouble(e.pos_z));
    GL11.glEnable(GL11.GL_LIGHTING);
    GL11.glPopMatrix();
}

/// java: RenderFallingSand.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderFallingSand, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.doRenderFallingSand(oop.cast(EntityFallingSand, var1), var2, var4, var6, var8, var9);
}
