const std = @import("std");

const java = @import("java");

const oop = java.oop;

const EntityGhast = @import("../entity/EntityGhast.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const ModelBase = @import("ModelBase.zig");
const ModelGhast = @import("ModelGhast.zig");
const Render = @import("Render.zig");
const RenderLiving = @import("RenderLiving.zig");

const GL11 = Render.GL11;

const RenderGhast = @This();

pub const Base = RenderLiving;

base: RenderLiving,

/// java: RenderGhast.<init>()V
pub fn init(gpa: std.mem.Allocator) RenderGhast {
    const model = gpa.create(ModelGhast) catch @panic("OOM");
    model.* = .init(gpa);
    var self: RenderGhast = .{ .base = .init(oop.cast(ModelBase, model), 0.5) };
    self.base.base.kind = .render_ghast;
    return self;
}

/// java: RenderGhast.func_4014_a(LEntityGhast;F)V
pub fn func_4014_a(_: *RenderGhast, var1: *EntityGhast, var2: f32) void {
    var var4: f32 = (@as(f32, @floatFromInt(var1.prev_attack_counter)) + @as(f32, @floatFromInt(var1.attack_counter -% var1.prev_attack_counter)) * var2) / 20.0;
    if (var4 < 0.0) {
        var4 = 0.0;
    }

    var4 = 1.0 / (var4 * var4 * var4 * var4 * var4 * 2.0 + 1.0);
    const var5 = (8.0 + var4) / 2.0;
    const var6 = (8.0 + 1.0 / var4) / 2.0;
    GL11.glScalef(var6, var5, var6);
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
}

/// java: RenderGhast.preRenderCallback(LEntityLiving;F)V
pub fn preRenderCallback(self: *RenderGhast, var1: *EntityLiving, var2: f32) void {
    self.func_4014_a(oop.cast(EntityGhast, var1), var2);
}
