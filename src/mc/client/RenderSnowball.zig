const java = @import("java");

const int = java.int;

const Entity = @import("../entity/Entity.zig");
const Render = @import("Render.zig");
const Tessellator = @import("Tessellator.zig");

const GL11 = Render.GL11;

const RenderSnowball = @This();

pub const Base = Render;

base: Render,
item_icon_index: i32,

/// java: RenderSnowball.<init>(I)V
pub fn init(item_icon_index: i32) RenderSnowball {
    var self: RenderSnowball = .{ .base = .init(), .item_icon_index = item_icon_index };
    self.base.kind = .render_snowball;
    return self;
}

/// java: RenderSnowball.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderSnowball, _: *Entity, var2: f64, var4: f64, var6: f64, _: f32, _: f32) void {
    GL11.glPushMatrix();
    GL11.glTranslatef(@floatCast(var2), @floatCast(var4), @floatCast(var6));
    GL11.glEnable(GL11.GL_RESCALE_NORMAL);
    GL11.glScalef(0.5, 0.5, 0.5);
    self.base.loadTexture("/gui/items.png");
    const var10 = &Tessellator.instance;
    const column = int.irem(self.item_icon_index, 16) *% 16;
    const row = int.idiv(self.item_icon_index, 16) *% 16;
    const var11: f32 = @as(f32, @floatFromInt(column +% 0)) / 256.0;
    const var12: f32 = @as(f32, @floatFromInt(column +% 16)) / 256.0;
    const var13: f32 = @as(f32, @floatFromInt(row +% 0)) / 256.0;
    const var14: f32 = @as(f32, @floatFromInt(row +% 16)) / 256.0;
    const var15: f32 = 1.0;
    const var16: f32 = 0.5;
    const var17: f32 = 0.25;
    GL11.glRotatef(180.0 - self.base.render_manager.player_view_y, 0.0, 1.0, 0.0);
    GL11.glRotatef(-self.base.render_manager.player_view_x, 1.0, 0.0, 0.0);
    var10.startDrawingQuads();
    var10.setNormal(0.0, 1.0, 0.0);
    var10.addVertexWithUV(@as(f32, 0.0) - var16, @as(f32, 0.0) - var17, 0.0, var11, var14);
    var10.addVertexWithUV(var15 - var16, @as(f32, 0.0) - var17, 0.0, var12, var14);
    var10.addVertexWithUV(var15 - var16, @as(f32, 1.0) - var17, 0.0, var12, var13);
    var10.addVertexWithUV(@as(f32, 0.0) - var16, @as(f32, 1.0) - var17, 0.0, var11, var13);
    var10.draw();
    GL11.glDisable(GL11.GL_RESCALE_NORMAL);
    GL11.glPopMatrix();
}
