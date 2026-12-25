const java = @import("java");

const oop = java.oop;

const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPig = @import("../entity/EntityPig.zig");
const ModelBase = @import("ModelBase.zig");
const RenderLiving = @import("RenderLiving.zig");

const RenderPig = @This();

pub const Base = RenderLiving;

base: RenderLiving,

/// java: RenderPig.<init>(LModelBase;LModelBase;F)V
pub fn init(var1: *ModelBase, var2: *ModelBase, var3: f32) RenderPig {
    var self: RenderPig = .{ .base = .init(var1, var3) };
    self.base.base.kind = .render_pig;
    self.base.setRenderPassModel(var2);
    return self;
}

/// java: RenderPig.renderSaddledPig(LEntityPig;IF)Z
pub fn renderSaddledPig(self: *RenderPig, var1: *EntityPig, var2: i32, _: f32) bool {
    self.base.base.loadTexture("/mob/saddle.png");
    return var2 == 0 and var1.getSaddled();
}

/// java: RenderPig.shouldRenderPass(LEntityLiving;IF)Z
pub fn shouldRenderPass(self: *RenderPig, var1: *EntityLiving, var2: i32, var3: f32) bool {
    return self.renderSaddledPig(oop.cast(EntityPig, var1), var2, var3);
}
