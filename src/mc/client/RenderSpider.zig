const std = @import("std");

const java = @import("java");

const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntitySpider = @import("../entity/EntitySpider.zig");
const ModelBase = @import("ModelBase.zig");
const ModelSpider = @import("ModelSpider.zig");
const Render = @import("Render.zig");
const RenderLiving = @import("RenderLiving.zig");

const GL11 = Render.GL11;

const RenderSpider = @This();

pub const Base = RenderLiving;

base: RenderLiving,

/// java: RenderSpider.<init>()V
pub fn init(gpa: std.mem.Allocator) RenderSpider {
    const model = gpa.create(ModelSpider) catch @panic("OOM");
    model.* = .init(gpa);
    var self: RenderSpider = .{ .base = .init(oop.cast(ModelBase, model), 1.0) };
    self.base.base.kind = .render_spider;
    const pass = gpa.create(ModelSpider) catch @panic("OOM");
    pass.* = .init(gpa);
    self.base.setRenderPassModel(oop.cast(ModelBase, pass));
    return self;
}

/// java: RenderSpider.setSpiderDeathMaxRotation(LEntitySpider;)F
pub fn setSpiderDeathMaxRotation(_: *RenderSpider, _: *EntitySpider) f32 {
    return 180.0;
}

/// java: RenderSpider.setSpiderEyeBrightness(LEntitySpider;IF)Z
pub fn setSpiderEyeBrightness(self: *RenderSpider, var1: *EntitySpider, var2: i32, _: f32) bool {
    if (var2 != 0) {
        return false;
    } else if (var2 != 0) {
        return false;
    } else {
        self.base.base.loadTexture("/mob/spider_eyes.png");
        const var4 = (1.0 - oop.virtual(Entity, "getEntityBrightness", oop.cast(Entity, var1), .{1.0})) * 0.5;
        GL11.glEnable(GL11.GL_BLEND);
        GL11.glDisable(GL11.GL_ALPHA_TEST);
        GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE_MINUS_SRC_ALPHA);
        GL11.glColor4f(1.0, 1.0, 1.0, var4);
        return true;
    }
}

/// java: RenderSpider.getDeathMaxRotation(LEntityLiving;)F
pub fn getDeathMaxRotation(self: *RenderSpider, var1: *EntityLiving) f32 {
    return self.setSpiderDeathMaxRotation(oop.cast(EntitySpider, var1));
}

/// java: RenderSpider.shouldRenderPass(LEntityLiving;IF)Z
pub fn shouldRenderPass(self: *RenderSpider, var1: *EntityLiving, var2: i32, var3: f32) bool {
    return self.setSpiderEyeBrightness(oop.cast(EntitySpider, var1), var2, var3);
}
