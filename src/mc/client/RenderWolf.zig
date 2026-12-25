const java = @import("java");

const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityWolf = @import("../entity/EntityWolf.zig");
const ModelBase = @import("ModelBase.zig");
const RenderLiving = @import("RenderLiving.zig");

const RenderWolf = @This();

pub const Base = RenderLiving;

base: RenderLiving,

/// java: RenderWolf.<init>(LModelBase;F)V
pub fn init(var1: *ModelBase, var2: f32) RenderWolf {
    var self: RenderWolf = .{ .base = .init(var1, var2) };
    self.base.base.kind = .render_wolf;
    return self;
}

/// java: RenderWolf.renderWolf(LEntityWolf;DDDFF)V
pub fn renderWolf(self: *RenderWolf, var1: *EntityWolf, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.base.doRenderLiving(oop.cast(EntityLiving, var1), var2, var4, var6, var8, var9);
}

/// java: RenderWolf.func_25004_a(LEntityWolf;F)F
pub fn func_25004_a(_: *RenderWolf, var1: *EntityWolf, _: f32) f32 {
    return var1.setTailRotation();
}

/// java: RenderWolf.func_25006_b(LEntityWolf;F)V
pub fn func_25006_b(_: *RenderWolf, _: *EntityWolf, _: f32) void {}

/// java: RenderWolf.preRenderCallback(LEntityLiving;F)V
pub fn preRenderCallback(self: *RenderWolf, var1: *EntityLiving, var2: f32) void {
    self.func_25006_b(oop.cast(EntityWolf, var1), var2);
}

/// java: RenderWolf.func_170_d(LEntityLiving;F)F
pub fn func_170_d(self: *RenderWolf, var1: *EntityLiving, var2: f32) f32 {
    return self.func_25004_a(oop.cast(EntityWolf, var1), var2);
}

/// java: RenderWolf.doRenderLiving(LEntityLiving;DDDFF)V
pub fn doRenderLiving(self: *RenderWolf, var1: *EntityLiving, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.renderWolf(oop.cast(EntityWolf, var1), var2, var4, var6, var8, var9);
}

/// java: RenderWolf.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderWolf, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.renderWolf(oop.cast(EntityWolf, var1), var2, var4, var6, var8, var9);
}
