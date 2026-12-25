const java = @import("java");

const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityLightningBolt = @import("../entity/EntityLightningBolt.zig");
const Render = @import("Render.zig");
const Tessellator = @import("Tessellator.zig");

const GL11 = Render.GL11;

const RenderLightningBolt = @This();

pub const Base = Render;

base: Render,

/// java: RenderLightningBolt.<init>()V
pub fn init() RenderLightningBolt {
    var self: RenderLightningBolt = .{ .base = .init() };
    self.base.kind = .render_lightning_bolt;
    return self;
}

/// java: RenderLightningBolt.func_27002_a(LEntityLightningBolt;DDDFF)V
pub fn func_27002_a(_: *RenderLightningBolt, var1: *EntityLightningBolt, var2: f64, var4: f64, var6: f64, _: f32, _: f32) void {
    const var10 = &Tessellator.instance;
    GL11.glDisable(GL11.GL_TEXTURE_2D);
    GL11.glDisable(GL11.GL_LIGHTING);
    GL11.glEnable(GL11.GL_BLEND);
    GL11.glBlendFunc(GL11.GL_SRC_ALPHA, GL11.GL_ONE);
    var var11: [8]f64 = @splat(0.0);
    var var12: [8]f64 = @splat(0.0);
    var var13: f64 = 0.0;
    var var15: f64 = 0.0;
    var var17: java.Random = .init(var1.field_27029_a);

    var var18: i32 = 7;
    while (var18 >= 0) : (var18 -= 1) {
        var11[@intCast(var18)] = var13;
        var12[@intCast(var18)] = var15;
        var13 += @floatFromInt(var17.nextIntBound(11) - 5);
        var15 += @floatFromInt(var17.nextIntBound(11) - 5);
    }

    var var45: i32 = 0;
    while (var45 < 4) : (var45 += 1) {
        var var46: java.Random = .init(var1.field_27029_a);

        var var19: i32 = 0;
        while (var19 < 3) : (var19 += 1) {
            var var20: i32 = 7;
            var var21: i32 = 0;
            if (var19 > 0) {
                var20 = 7 - var19;
            }

            if (var19 > 0) {
                var21 = var20 - 2;
            }

            var var22 = var11[@intCast(var20)] - var13;
            var var24 = var12[@intCast(var20)] - var15;

            var var26 = var20;
            while (var26 >= var21) : (var26 -= 1) {
                const var27 = var22;
                const var29 = var24;
                if (var19 == 0) {
                    var22 += @floatFromInt(var46.nextIntBound(11) - 5);
                    var24 += @floatFromInt(var46.nextIntBound(11) - 5);
                } else {
                    var22 += @floatFromInt(var46.nextIntBound(31) - 15);
                    var24 += @floatFromInt(var46.nextIntBound(31) - 15);
                }

                var10.startDrawing(5);
                const var31: f32 = 0.5;
                var10.setColorRGBA_F(@as(f32, 0.9) * var31, @as(f32, 0.9) * var31, @as(f32, 1.0) * var31, 0.3);
                var var32: f64 = 0.1 + @as(f64, @floatFromInt(var45)) * 0.2;
                if (var19 == 0) {
                    var32 *= @as(f64, @floatFromInt(var26)) * 0.1 + 1.0;
                }

                var var34: f64 = 0.1 + @as(f64, @floatFromInt(var45)) * 0.2;
                if (var19 == 0) {
                    var34 *= @as(f64, @floatFromInt(var26 - 1)) * 0.1 + 1.0;
                }

                var var36: i32 = 0;
                while (var36 < 5) : (var36 += 1) {
                    var var37 = var2 + 0.5 - var32;
                    var var39 = var6 + 0.5 - var32;
                    if (var36 == 1 or var36 == 2) {
                        var37 += var32 * 2.0;
                    }

                    if (var36 == 2 or var36 == 3) {
                        var39 += var32 * 2.0;
                    }

                    var var41 = var2 + 0.5 - var34;
                    var var43 = var6 + 0.5 - var34;
                    if (var36 == 1 or var36 == 2) {
                        var41 += var34 * 2.0;
                    }

                    if (var36 == 2 or var36 == 3) {
                        var43 += var34 * 2.0;
                    }

                    var10.addVertex(var41 + var22, var4 + @as(f64, @floatFromInt(var26 * 16)), var43 + var24);
                    var10.addVertex(var37 + var27, var4 + @as(f64, @floatFromInt((var26 + 1) * 16)), var39 + var29);
                }

                var10.draw();
            }
        }
    }

    GL11.glDisable(GL11.GL_BLEND);
    GL11.glEnable(GL11.GL_LIGHTING);
    GL11.glEnable(GL11.GL_TEXTURE_2D);
}

/// java: RenderLightningBolt.doRender(LEntity;DDDFF)V
pub fn doRender(self: *RenderLightningBolt, var1: *Entity, var2: f64, var4: f64, var6: f64, var8: f32, var9: f32) void {
    self.func_27002_a(oop.cast(EntityLightningBolt, var1), var2, var4, var6, var8, var9);
}
