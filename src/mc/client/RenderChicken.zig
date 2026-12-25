const java = @import("java");

const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityChicken = @import("../entity/EntityChicken.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const MathHelper = @import("../util/MathHelper.zig");
const ModelBase = @import("ModelBase.zig");
const RenderLiving = @import("RenderLiving.zig");

const RenderChicken = @This();

pub const Base = RenderLiving;

base: RenderLiving,

/// java: RenderChicken.<init>(LModelBase;F)V
pub fn init(var1: *ModelBase, var2: f32) RenderChicken {
    var self: RenderChicken = .{ .base = .init(var1, var2) };
    self.base.base.kind = .render_chicken;
    return self;
}

/// java: RenderChicken.renderChicken(LEntityChicken;DDDFF)V
pub fn renderChicken(self: *RenderChicken, var1: *EntityChicken, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.base.doRenderLiving(oop.cast(EntityLiving, var1), var2, var4, var6, var8, var9);
}

/// java: RenderChicken.getWingRotation(LEntityChicken;F)F
pub fn getWingRotation(_: *RenderChicken, var1: *EntityChicken, var2: f32) f32 {
    const var3 = var1.field_756_e + (var1.field_752_b - var1.field_756_e) * var2;
    const var4 = var1.field_757_d + (var1.dest_pos - var1.field_757_d) * var2;
    return (MathHelper.sin(var3) + 1.0) * var4;
}

/// java: RenderChicken.func_170_d(LEntityLiving;F)F
pub fn func_170_d(self: *RenderChicken, var1: *EntityLiving, var2: f32) f32 {
    return self.getWingRotation(oop.cast(EntityChicken, var1), var2);
}

/// java: RenderChicken.doRenderLiving(LEntityLiving;DDDFF)V
pub fn doRenderLiving(self: *RenderChicken, var1: *EntityLiving, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.renderChicken(oop.cast(EntityChicken, var1), var2, var4, var6, var8, var9);
}

/// java: RenderChicken.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderChicken, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.renderChicken(oop.cast(EntityChicken, var1), var2, var4, var6, var8, var9);
}
