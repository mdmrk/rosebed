const java = @import("java");

const int = java.int;
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityFireball = @import("../entity/EntityFireball.zig");
const Item = @import("../item/Item.zig");
const Items = @import("../item/Items.zig");
const Render = @import("Render.zig");
const Tessellator = @import("Tessellator.zig");

const GL11 = Render.GL11;

const RenderFireball = @This();

pub const Base = Render;

base: Render,

/// java: RenderFireball.<init>()V
pub fn init() RenderFireball {
    var self: RenderFireball = .{ .base = .init() };
    self.base.kind = .render_fireball;
    return self;
}

/// java: RenderFireball.func_4012_a(LEntityFireball;DDDFF)V
pub fn func_4012_a(self: *RenderFireball, _: *EntityFireball, var2: f64, var4: f64, var6: f64, _: f32, _: f32) void {
    GL11.glPushMatrix();
    GL11.glTranslatef(@floatCast(var2), @floatCast(var4), @floatCast(var6));
    GL11.glEnable(GL11.GL_RESCALE_NORMAL);
    const var10: f32 = 2.0;
    GL11.glScalef(var10 / 1.0, var10 / 1.0, var10 / 1.0);
    const var11 = oop.virtual(Item, "getIconFromDamage", Item.itemsList[Items.id.snowball].?, .{0});
    self.base.loadTexture("/gui/items.png");
    const var12 = &Tessellator.instance;
    const var13 = @as(f32, @floatFromInt(int.irem(var11, 16) *% 16 +% 0)) / 256.0;
    const var14 = @as(f32, @floatFromInt(int.irem(var11, 16) *% 16 +% 16)) / 256.0;
    const var15 = @as(f32, @floatFromInt(int.idiv(var11, 16) *% 16 +% 0)) / 256.0;
    const var16 = @as(f32, @floatFromInt(int.idiv(var11, 16) *% 16 +% 16)) / 256.0;
    const var17: f32 = 1.0;
    const var18: f32 = 0.5;
    const var19: f32 = 0.25;
    GL11.glRotatef(180.0 - self.base.render_manager.player_view_y, 0.0, 1.0, 0.0);
    GL11.glRotatef(-self.base.render_manager.player_view_x, 1.0, 0.0, 0.0);
    var12.startDrawingQuads();
    var12.setNormal(0.0, 1.0, 0.0);
    var12.addVertexWithUV(@as(f32, 0.0) - var18, @as(f32, 0.0) - var19, 0.0, var13, var16);
    var12.addVertexWithUV(var17 - var18, @as(f32, 0.0) - var19, 0.0, var14, var16);
    var12.addVertexWithUV(var17 - var18, @as(f32, 1.0) - var19, 0.0, var14, var15);
    var12.addVertexWithUV(@as(f32, 0.0) - var18, @as(f32, 1.0) - var19, 0.0, var13, var15);
    var12.draw();
    GL11.glDisable(GL11.GL_RESCALE_NORMAL);
    GL11.glPopMatrix();
}

/// java: RenderFireball.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderFireball, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.func_4012_a(oop.cast(EntityFireball, var1), var2, var4, var6, var8, var9);
}
