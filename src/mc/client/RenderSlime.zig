const java = @import("java");

const oop = java.oop;

const EntityLiving = @import("../entity/EntityLiving.zig");
const EntitySlime = @import("../entity/EntitySlime.zig");
const ModelBase = @import("ModelBase.zig");
const Render = @import("Render.zig");
const RenderLiving = @import("RenderLiving.zig");

const GL11 = Render.GL11;

const RenderSlime = @This();

pub const Base = RenderLiving;

base: RenderLiving,
scale_amount: *ModelBase,

/// java: RenderSlime.<init>(LModelBase;LModelBase;F)V
pub fn init(var1: *ModelBase, var2: *ModelBase, var3: f32) RenderSlime {
    var self: RenderSlime = .{ .base = .init(var1, var3), .scale_amount = var2 };
    self.base.base.kind = .render_slime;
    return self;
}

/// java: RenderSlime.renderSlimePassModel(LEntitySlime;IF)Z
pub fn renderSlimePassModel(self: *RenderSlime, _: *EntitySlime, var2: i32, _: f32) bool {
    if (var2 == 0) {
        self.base.setRenderPassModel(self.scale_amount);
        GL11.glEnable(GL11.GL_NORMALIZE);
        GL11.glEnable(GL11.GL_BLEND);
        GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
        return true;
    } else {
        if (var2 == 1) {
            GL11.glDisable(GL11.GL_BLEND);
            GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
        }

        return false;
    }
}

/// java: RenderSlime.scaleSlime(LEntitySlime;F)V
pub fn scaleSlime(_: *RenderSlime, var1: *EntitySlime, var2: f32) void {
    const var3 = var1.getSlimeSize();
    const var4 = (var1.field_767_b + (var1.field_768_a - var1.field_767_b) * var2) / (@as(f32, @floatFromInt(var3)) * 0.5 + 1.0);
    const var5 = 1.0 / (var4 + 1.0);
    const var6: f32 = @floatFromInt(var3);
    GL11.glScalef(var5 * var6, 1.0 / var5 * var6, var5 * var6);
}

/// java: RenderSlime.preRenderCallback(LEntityLiving;F)V
pub fn preRenderCallback(self: *RenderSlime, var1: *EntityLiving, var2: f32) void {
    self.scaleSlime(oop.cast(EntitySlime, var1), var2);
}

/// java: RenderSlime.shouldRenderPass(LEntityLiving;IF)Z
pub fn shouldRenderPass(self: *RenderSlime, var1: *EntityLiving, var2: i32, var3: f32) bool {
    return self.renderSlimePassModel(oop.cast(EntitySlime, var1), var2, var3);
}
