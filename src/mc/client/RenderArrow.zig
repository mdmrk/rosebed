const java = @import("java");

const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityArrow = @import("../entity/EntityArrow.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Render = @import("Render.zig");
const Tessellator = @import("Tessellator.zig");

const GL11 = Render.GL11;

const RenderArrow = @This();

pub const Base = Render;

base: Render,

/// java: RenderArrow.<init>()V
pub fn init() RenderArrow {
    var self: RenderArrow = .{ .base = .init() };
    self.base.kind = .render_arrow;
    return self;
}

/// java: RenderArrow.renderArrow(LEntityArrow;DDDFF)V
pub fn renderArrow(self: *RenderArrow, var1: *EntityArrow, var2: f64, var4: f64, var6: f64, _: f32, var9: f32) void {
    const e = &var1.base;
    if (e.prev_rotation_yaw != 0.0 or e.prev_rotation_pitch != 0.0) {
        self.base.loadTexture("/item/arrows.png");
        GL11.glPushMatrix();
        GL11.glTranslatef(@floatCast(var2), @floatCast(var4), @floatCast(var6));
        GL11.glRotatef(e.prev_rotation_yaw + (e.rotation_yaw - e.prev_rotation_yaw) * var9 - 90.0, 0.0, 1.0, 0.0);
        GL11.glRotatef(e.prev_rotation_pitch + (e.rotation_pitch - e.prev_rotation_pitch) * var9, 0.0, 0.0, 1.0);
        const var10 = &Tessellator.instance;
        const var11: i32 = 0;
        const var12: f32 = 0.0;
        const var13: f32 = 0.5;
        const var14: f32 = @as(f32, @floatFromInt(0 + var11 * 10)) / 32.0;
        const var15: f32 = @as(f32, @floatFromInt(5 + var11 * 10)) / 32.0;
        const var16: f32 = 0.0;
        const var17: f32 = 0.15625;
        const var18: f32 = @as(f32, @floatFromInt(5 + var11 * 10)) / 32.0;
        const var19: f32 = @as(f32, @floatFromInt(10 + var11 * 10)) / 32.0;
        const var20: f32 = 0.05625;
        GL11.glEnable(GL11.GL_RESCALE_NORMAL);
        const var21 = @as(f32, @floatFromInt(var1.arrow_shake)) - var9;
        if (var21 > 0.0) {
            const var22 = -MathHelper.sin(var21 * 3.0) * var21;
            GL11.glRotatef(var22, 0.0, 0.0, 1.0);
        }

        GL11.glRotatef(45.0, 1.0, 0.0, 0.0);
        GL11.glScalef(var20, var20, var20);
        GL11.glTranslatef(-4.0, 0.0, 0.0);
        GL11.glNormal3f(var20, 0.0, 0.0);
        var10.startDrawingQuads();
        var10.addVertexWithUV(-7.0, -2.0, -2.0, var16, var18);
        var10.addVertexWithUV(-7.0, -2.0, 2.0, var17, var18);
        var10.addVertexWithUV(-7.0, 2.0, 2.0, var17, var19);
        var10.addVertexWithUV(-7.0, 2.0, -2.0, var16, var19);
        var10.draw();
        GL11.glNormal3f(-var20, 0.0, 0.0);
        var10.startDrawingQuads();
        var10.addVertexWithUV(-7.0, 2.0, -2.0, var16, var18);
        var10.addVertexWithUV(-7.0, 2.0, 2.0, var17, var18);
        var10.addVertexWithUV(-7.0, -2.0, 2.0, var17, var19);
        var10.addVertexWithUV(-7.0, -2.0, -2.0, var16, var19);
        var10.draw();

        var var23: i32 = 0;
        while (var23 < 4) : (var23 += 1) {
            GL11.glRotatef(90.0, 1.0, 0.0, 0.0);
            GL11.glNormal3f(0.0, 0.0, var20);
            var10.startDrawingQuads();
            var10.addVertexWithUV(-8.0, -2.0, 0.0, var12, var14);
            var10.addVertexWithUV(8.0, -2.0, 0.0, var13, var14);
            var10.addVertexWithUV(8.0, 2.0, 0.0, var13, var15);
            var10.addVertexWithUV(-8.0, 2.0, 0.0, var12, var15);
            var10.draw();
        }

        GL11.glDisable(GL11.GL_RESCALE_NORMAL);
        GL11.glPopMatrix();
    }
}

/// java: RenderArrow.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderArrow, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.renderArrow(oop.cast(EntityArrow, var1), var2, var4, var6, var8, var9);
}
