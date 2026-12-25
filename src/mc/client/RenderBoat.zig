const std = @import("std");

const java = @import("java");

const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityBoat = @import("../entity/EntityBoat.zig");
const MathHelper = @import("../util/MathHelper.zig");
const ModelBoat = @import("ModelBoat.zig");
const Render = @import("Render.zig");

const GL11 = Render.GL11;

const RenderBoat = @This();

pub const Base = Render;

base: Render,
model_boat: ModelBoat,

/// java: RenderBoat.<init>()V
pub fn init(gpa: std.mem.Allocator) RenderBoat {
    var self: RenderBoat = .{ .base = .init(), .model_boat = undefined };
    self.base.kind = .render_boat;
    self.base.shadow_size = 0.5;
    self.model_boat = .init(gpa);
    return self;
}

/// java: RenderBoat.func_157_a(LEntityBoat;DDDFF)V
pub fn func_157_a(self: *RenderBoat, var1: *EntityBoat, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    GL11.glPushMatrix();
    GL11.glTranslatef(@floatCast(var2), @floatCast(var4), @floatCast(var6));
    GL11.glRotatef(180.0 - var8, 0.0, 1.0, 0.0);
    const var10 = @as(f32, @floatFromInt(var1.boat_time_since_hit)) - var9;
    var var11 = @as(f32, @floatFromInt(var1.boat_current_damage)) - var9;
    if (var11 < 0.0) {
        var11 = 0.0;
    }

    if (var10 > 0.0) {
        GL11.glRotatef(MathHelper.sin(var10) * var10 * var11 / 10.0 * @as(f32, @floatFromInt(var1.boat_rock_direction)), 1.0, 0.0, 0.0);
    }

    self.base.loadTexture("/terrain.png");
    const var12: f32 = 12.0 / 16.0;
    GL11.glScalef(var12, var12, var12);
    GL11.glScalef(1.0 / var12, 1.0 / var12, 1.0 / var12);
    self.base.loadTexture("/item/boat.png");
    GL11.glScalef(-1.0, -1.0, 1.0);
    self.model_boat.render(0.0, 0.0, -0.1, 0.0, 0.0, 1.0 / 16.0);
    GL11.glPopMatrix();
}

/// java: RenderBoat.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderBoat, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.func_157_a(oop.cast(EntityBoat, var1), var2, var4, var6, var8, var9);
}
