const java = @import("java");

const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntitySquid = @import("../entity/EntitySquid.zig");
const ModelBase = @import("ModelBase.zig");
const Render = @import("Render.zig");
const RenderLiving = @import("RenderLiving.zig");

const GL11 = Render.GL11;

const RenderSquid = @This();

pub const Base = RenderLiving;

base: RenderLiving,

/// java: RenderSquid.<init>(LModelBase;F)V
pub fn init(var1: *ModelBase, var2: f32) RenderSquid {
    var self: RenderSquid = .{ .base = .init(var1, var2) };
    self.base.base.kind = .render_squid;
    return self;
}

/// java: RenderSquid.func_21008_a(LEntitySquid;DDDFF)V
pub fn func_21008_a(self: *RenderSquid, var1: *EntitySquid, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.base.doRenderLiving(oop.cast(EntityLiving, var1), var2, var4, var6, var8, var9);
}

/// java: RenderSquid.func_21007_a(LEntitySquid;FFF)V
pub fn func_21007_a(_: *RenderSquid, var1: *EntitySquid, _: f32, var3: f32, var4: f32) void {
    const var5 = var1.field_21088_b + (var1.field_21089_a - var1.field_21088_b) * var4;
    const var6 = var1.field_21086_f + (var1.field_21087_c - var1.field_21086_f) * var4;
    GL11.glTranslatef(0.0, 0.5, 0.0);
    GL11.glRotatef(180.0 - var3, 0.0, 1.0, 0.0);
    GL11.glRotatef(var5, 1.0, 0.0, 0.0);
    GL11.glRotatef(var6, 0.0, 1.0, 0.0);
    GL11.glTranslatef(0.0, -1.2, 0.0);
}

/// java: RenderSquid.func_21005_a(LEntitySquid;F)V
pub fn func_21005_a(_: *RenderSquid, _: *EntitySquid, _: f32) void {}

/// java: RenderSquid.func_21006_b(LEntitySquid;F)F
pub fn func_21006_b(_: *RenderSquid, var1: *EntitySquid, var2: f32) f32 {
    const var3 = var1.field_21082_j + (var1.field_21083_i - var1.field_21082_j) * var2;
    return var3;
}

/// java: RenderSquid.preRenderCallback(LEntityLiving;F)V
pub fn preRenderCallback(self: *RenderSquid, var1: *EntityLiving, var2: f32) void {
    self.func_21005_a(oop.cast(EntitySquid, var1), var2);
}

/// java: RenderSquid.func_170_d(LEntityLiving;F)F
pub fn func_170_d(self: *RenderSquid, var1: *EntityLiving, var2: f32) f32 {
    return self.func_21006_b(oop.cast(EntitySquid, var1), var2);
}

/// java: RenderSquid.rotateCorpse(LEntityLiving;FFF)V
pub fn rotateCorpse(self: *RenderSquid, var1: *EntityLiving, var2: f32, var3: f32, var4: f32) void {
    self.func_21007_a(oop.cast(EntitySquid, var1), var2, var3, var4);
}

/// java: RenderSquid.doRenderLiving(LEntityLiving;DDDFF)V
pub fn doRenderLiving(self: *RenderSquid, var1: *EntityLiving, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.func_21008_a(oop.cast(EntitySquid, var1), var2, var4, var6, var8, var9);
}

/// java: RenderSquid.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderSquid, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.func_21008_a(oop.cast(EntitySquid, var1), var2, var4, var6, var8, var9);
}
