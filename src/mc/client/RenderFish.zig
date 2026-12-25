const std = @import("std");

const java = @import("java");

const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityFish = @import("../entity/EntityFish.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Vec3D = @import("../util/Vec3D.zig");
const Render = @import("Render.zig");
const Tessellator = @import("Tessellator.zig");

const GL11 = Render.GL11;

const RenderFish = @This();

pub const Base = Render;

base: Render,

const pi_f: f32 = @floatCast(std.math.pi);

/// java: RenderFish.<init>()V
pub fn init() RenderFish {
    var self: RenderFish = .{ .base = .init() };
    self.base.kind = .render_fish;
    return self;
}

/// java: RenderFish.func_4011_a(LEntityFish;DDDFF)V
pub fn func_4011_a(self: *RenderFish, var1: *EntityFish, var2: f64, var4: f64, var6: f64, _: f32, var9: f32) void {
    GL11.glPushMatrix();
    GL11.glTranslatef(@floatCast(var2), @floatCast(var4), @floatCast(var6));
    GL11.glEnable(GL11.GL_RESCALE_NORMAL);
    GL11.glScalef(0.5, 0.5, 0.5);
    const var10: i32 = 1;
    const var11: i32 = 2;
    self.base.loadTexture("/particles.png");
    const var12 = &Tessellator.instance;
    const var13 = @as(f32, @floatFromInt(var10 * 8 + 0)) / 128.0;
    const var14 = @as(f32, @floatFromInt(var10 * 8 + 8)) / 128.0;
    const var15 = @as(f32, @floatFromInt(var11 * 8 + 0)) / 128.0;
    const var16 = @as(f32, @floatFromInt(var11 * 8 + 8)) / 128.0;
    const var17: f32 = 1.0;
    const var18: f32 = 0.5;
    const var19: f32 = 0.5;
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
    if (var1.angler) |angler| {
        const living = &angler.base;
        const a = &living.base;
        var var20: f32 = (a.prev_rotation_yaw + (a.rotation_yaw - a.prev_rotation_yaw) * var9) * pi_f / 180.0;
        var var21: f64 = MathHelper.sin(var20);
        var var23: f64 = MathHelper.cos(var20);
        const var25 = living.getSwingProgress(var9);
        const var26 = MathHelper.sin(MathHelper.sqrtFloat(var25) * pi_f);
        var var27 = Vec3D.createVector(-0.5, 0.03, 0.8);
        var27.rotateAroundX(-(a.prev_rotation_pitch + (a.rotation_pitch - a.prev_rotation_pitch) * var9) * pi_f / 180.0);
        var27.rotateAroundY(-(a.prev_rotation_yaw + (a.rotation_yaw - a.prev_rotation_yaw) * var9) * pi_f / 180.0);
        var27.rotateAroundY(var26 * 0.5);
        var27.rotateAroundX(-var26 * 0.7);
        const partial: f64 = var9;
        var var28 = a.prev_pos_x + (a.pos_x - a.prev_pos_x) * partial + var27.x_coord;
        var var30 = a.prev_pos_y + (a.pos_y - a.prev_pos_y) * partial + var27.y_coord;
        var var32 = a.prev_pos_z + (a.pos_z - a.prev_pos_z) * partial + var27.z_coord;
        if (self.base.render_manager.options.third_person_view) {
            var20 = (living.prev_render_yaw_offset + (living.render_yaw_offset - living.prev_render_yaw_offset) * var9) * pi_f / 180.0;
            var21 = MathHelper.sin(var20);
            var23 = MathHelper.cos(var20);
            var28 = a.prev_pos_x + (a.pos_x - a.prev_pos_x) * partial - var23 * 0.35 - var21 * 0.85;
            var30 = a.prev_pos_y + (a.pos_y - a.prev_pos_y) * partial - 0.45;
            var32 = a.prev_pos_z + (a.pos_z - a.prev_pos_z) * partial - var21 * 0.35 + var23 * 0.85;
        }

        const e = &var1.base;
        const var34 = e.prev_pos_x + (e.pos_x - e.prev_pos_x) * partial;
        const var36 = e.prev_pos_y + (e.pos_y - e.prev_pos_y) * partial + 0.25;
        const var38 = e.prev_pos_z + (e.pos_z - e.prev_pos_z) * partial;
        const var40: f64 = @as(f32, @floatCast(var28 - var34));
        const var42: f64 = @as(f32, @floatCast(var30 - var36));
        const var44: f64 = @as(f32, @floatCast(var32 - var38));
        GL11.glDisable(GL11.GL_TEXTURE_2D);
        GL11.glDisable(GL11.GL_LIGHTING);
        var12.startDrawing(3);
        var12.setColorOpaque_I(0);
        const var46: i32 = 16;

        var var47: i32 = 0;
        while (var47 <= var46) : (var47 += 1) {
            const var48 = @as(f32, @floatFromInt(var47)) / @as(f32, @floatFromInt(var46));
            var12.addVertex(var2 + var40 * @as(f64, var48), var4 + var42 * @as(f64, var48 * var48 + var48) * 0.5 + 0.25, var6 + var44 * @as(f64, var48));
        }

        var12.draw();
        GL11.glEnable(GL11.GL_LIGHTING);
        GL11.glEnable(GL11.GL_TEXTURE_2D);
    }
}

/// java: RenderFish.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderFish, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.func_4011_a(oop.cast(EntityFish, var1), var2, var4, var6, var8, var9);
}
