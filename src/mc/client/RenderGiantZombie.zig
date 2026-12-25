const java = @import("java");

const oop = java.oop;

const EntityGiantZombie = @import("../entity/EntityGiantZombie.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const ModelBase = @import("ModelBase.zig");
const Render = @import("Render.zig");
const RenderLiving = @import("RenderLiving.zig");

const GL11 = Render.GL11;

const RenderGiantZombie = @This();

pub const Base = RenderLiving;

base: RenderLiving,
scale: f32,

/// java: RenderGiantZombie.<init>(LModelBase;FF)V
pub fn init(var1: *ModelBase, var2: f32, var3: f32) RenderGiantZombie {
    var self: RenderGiantZombie = .{ .base = .init(var1, var2 * var3), .scale = var3 };
    self.base.base.kind = .render_giant_zombie;
    return self;
}

/// java: RenderGiantZombie.preRenderScale(LEntityGiantZombie;F)V
pub fn preRenderScale(self: *RenderGiantZombie, _: *EntityGiantZombie, _: f32) void {
    GL11.glScalef(self.scale, self.scale, self.scale);
}

/// java: RenderGiantZombie.preRenderCallback(LEntityLiving;F)V
pub fn preRenderCallback(self: *RenderGiantZombie, var1: *EntityLiving, var2: f32) void {
    self.preRenderScale(oop.cast(EntityGiantZombie, var1), var2);
}
