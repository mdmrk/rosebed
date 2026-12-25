const java = @import("java");

const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityCow = @import("../entity/EntityCow.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const ModelBase = @import("ModelBase.zig");
const RenderLiving = @import("RenderLiving.zig");

const RenderCow = @This();

pub const Base = RenderLiving;

base: RenderLiving,

/// java: RenderCow.<init>(LModelBase;F)V
pub fn init(var1: *ModelBase, var2: f32) RenderCow {
    var self: RenderCow = .{ .base = .init(var1, var2) };
    self.base.base.kind = .render_cow;
    return self;
}

/// java: RenderCow.renderCow(LEntityCow;DDDFF)V
pub fn renderCow(self: *RenderCow, var1: *EntityCow, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.base.doRenderLiving(oop.cast(EntityLiving, var1), var2, var4, var6, var8, var9);
}

/// java: RenderCow.doRenderLiving(LEntityLiving;DDDFF)V
pub fn doRenderLiving(self: *RenderCow, var1: *EntityLiving, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.renderCow(oop.cast(EntityCow, var1), var2, var4, var6, var8, var9);
}

/// java: RenderCow.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderCow, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.renderCow(oop.cast(EntityCow, var1), var2, var4, var6, var8, var9);
}
