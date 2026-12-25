const std = @import("std");

const java = @import("java");

const int = java.int;
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityCreeper = @import("../entity/EntityCreeper.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const MathHelper = @import("../util/MathHelper.zig");
const ModelBase = @import("ModelBase.zig");
const ModelCreeper = @import("ModelCreeper.zig");
const Render = @import("Render.zig");
const RenderLiving = @import("RenderLiving.zig");

const GL11 = Render.GL11;

const RenderCreeper = @This();

pub const Base = RenderLiving;

base: RenderLiving,
field_27008_a: *ModelCreeper,

/// java: RenderCreeper.<init>()V
pub fn init(gpa: std.mem.Allocator) RenderCreeper {
    const powered = gpa.create(ModelCreeper) catch @panic("OOM");
    powered.* = .initExpanded(gpa, 2.0);
    const model = gpa.create(ModelCreeper) catch @panic("OOM");
    model.* = .init(gpa);
    var self: RenderCreeper = .{ .base = .init(oop.cast(ModelBase, model), 0.5), .field_27008_a = powered };
    self.base.base.kind = .render_creeper;
    return self;
}

/// java: RenderCreeper.updateCreeperScale(LEntityCreeper;F)V
pub fn updateCreeperScale(_: *RenderCreeper, var1: *EntityCreeper, var2: f32) void {
    var var4 = var1.setCreeperFlashTime(var2);
    const var5 = 1.0 + MathHelper.sin(var4 * 100.0) * var4 * 0.01;
    if (var4 < 0.0) {
        var4 = 0.0;
    }

    if (var4 > 1.0) {
        var4 = 1.0;
    }

    var4 *= var4;
    var4 *= var4;
    const var6 = (1.0 + var4 * 0.4) * var5;
    const var7 = (1.0 + var4 * 0.1) / var5;
    GL11.glScalef(var6, var7, var6);
}

/// java: RenderCreeper.updateCreeperColorMultiplier(LEntityCreeper;FF)I
pub fn updateCreeperColorMultiplier(_: *RenderCreeper, var1: *EntityCreeper, _: f32, var3: f32) i32 {
    const var5 = var1.setCreeperFlashTime(var3);
    if (int.irem(int.f2i(var5 * 10.0), 2) == 0) {
        return 0;
    } else {
        var var6 = int.f2i(var5 * 0.2 * 255.0);
        if (var6 < 0) {
            var6 = 0;
        }

        if (var6 > 255) {
            var6 = 255;
        }

        const var7: i32 = 255;
        const var8: i32 = 255;
        const var9: i32 = 255;
        return int.ishl(var6, 24) | int.ishl(var7, 16) | int.ishl(var8, 8) | var9;
    }
}

/// java: RenderCreeper.func_27006_a(LEntityCreeper;IF)Z
pub fn func_27006_a(self: *RenderCreeper, var1: *EntityCreeper, var2: i32, var3: f32) bool {
    if (var1.getPowered()) {
        if (var2 == 1) {
            const var4 = @as(f32, @floatFromInt(oop.cast(Entity, var1).ticks_existed)) + var3;
            self.base.base.loadTexture("/armor/power.png");
            GL11.glMatrixMode(GL11.GL_TEXTURE);
            GL11.glLoadIdentity();
            const var5 = var4 * 0.01;
            const var6 = var4 * 0.01;
            GL11.glTranslatef(var5, var6, 0.0);
            self.base.setRenderPassModel(oop.cast(ModelBase, self.field_27008_a));
            GL11.glMatrixMode(GL11.GL_MODELVIEW);
            GL11.glEnable(GL11.GL_BLEND);
            const var7: f32 = 0.5;
            GL11.glColor4f(var7, var7, var7, 1.0);
            GL11.glDisable(GL11.GL_LIGHTING);
            GL11.glBlendFunc(GL11.GL_ONE, GL11.GL_ONE);
            return true;
        }

        if (var2 == 2) {
            GL11.glMatrixMode(GL11.GL_TEXTURE);
            GL11.glLoadIdentity();
            GL11.glMatrixMode(GL11.GL_MODELVIEW);
            GL11.glEnable(GL11.GL_LIGHTING);
            GL11.glDisable(GL11.GL_BLEND);
        }
    }

    return false;
}

/// java: RenderCreeper.func_27007_b(LEntityCreeper;IF)Z
pub fn func_27007_b(_: *RenderCreeper, _: *EntityCreeper, _: i32, _: f32) bool {
    return false;
}

/// java: RenderCreeper.preRenderCallback(LEntityLiving;F)V
pub fn preRenderCallback(self: *RenderCreeper, var1: *EntityLiving, var2: f32) void {
    self.updateCreeperScale(oop.cast(EntityCreeper, var1), var2);
}

/// java: RenderCreeper.getColorMultiplier(LEntityLiving;FF)I
pub fn getColorMultiplier(self: *RenderCreeper, var1: *EntityLiving, var2: f32, var3: f32) i32 {
    return self.updateCreeperColorMultiplier(oop.cast(EntityCreeper, var1), var2, var3);
}

/// java: RenderCreeper.shouldRenderPass(LEntityLiving;IF)Z
pub fn shouldRenderPass(self: *RenderCreeper, var1: *EntityLiving, var2: i32, var3: f32) bool {
    return self.func_27006_a(oop.cast(EntityCreeper, var1), var2, var3);
}

/// java: RenderCreeper.func_27005_b(LEntityLiving;IF)Z
pub fn func_27005_b(self: *RenderCreeper, var1: *EntityLiving, var2: i32, var3: f32) bool {
    return self.func_27007_b(oop.cast(EntityCreeper, var1), var2, var3);
}
