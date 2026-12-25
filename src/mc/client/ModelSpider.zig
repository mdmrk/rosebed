const std = @import("std");

const java = @import("java");

const oop = java.oop;

const MathHelper = @import("../util/MathHelper.zig");
const ModelBase = @import("ModelBase.zig");
const ModelRenderer = @import("ModelRenderer.zig");

const ModelSpider = @This();
const pi_f: f32 = @floatCast(std.math.pi);

pub const Base = ModelBase;

base: ModelBase,
spider_head: ModelRenderer,
spider_neck: ModelRenderer,
spider_body: ModelRenderer,
spider_leg1: ModelRenderer,
spider_leg2: ModelRenderer,
spider_leg3: ModelRenderer,
spider_leg4: ModelRenderer,
spider_leg5: ModelRenderer,
spider_leg6: ModelRenderer,
spider_leg7: ModelRenderer,
spider_leg8: ModelRenderer,

/// java: ModelSpider.<init>()V
pub fn init(gpa: std.mem.Allocator) ModelSpider {
    var self: ModelSpider = .{
        .base = .init(.model_spider),
        .spider_head = undefined,
        .spider_neck = undefined,
        .spider_body = undefined,
        .spider_leg1 = undefined,
        .spider_leg2 = undefined,
        .spider_leg3 = undefined,
        .spider_leg4 = undefined,
        .spider_leg5 = undefined,
        .spider_leg6 = undefined,
        .spider_leg7 = undefined,
        .spider_leg8 = undefined,
    };
    const var1: f32 = 0.0;
    self.spider_head = .init(gpa, 32, 4);
    self.spider_head.addBoxExpanded(-4.0, -4.0, -8.0, 8, 8, 8, var1);
    self.spider_head.setRotationPoint(0.0, 15.0, -3.0);
    self.spider_neck = .init(gpa, 0, 0);
    self.spider_neck.addBoxExpanded(-3.0, -3.0, -3.0, 6, 6, 6, var1);
    self.spider_neck.setRotationPoint(0.0, 15.0, 0.0);
    self.spider_body = .init(gpa, 0, 12);
    self.spider_body.addBoxExpanded(-5.0, -4.0, -6.0, 10, 8, 12, var1);
    self.spider_body.setRotationPoint(0.0, 15.0, 9.0);
    self.spider_leg1 = .init(gpa, 18, 0);
    self.spider_leg1.addBoxExpanded(-15.0, -1.0, -1.0, 16, 2, 2, var1);
    self.spider_leg1.setRotationPoint(-4.0, 15.0, 2.0);
    self.spider_leg2 = .init(gpa, 18, 0);
    self.spider_leg2.addBoxExpanded(-1.0, -1.0, -1.0, 16, 2, 2, var1);
    self.spider_leg2.setRotationPoint(4.0, 15.0, 2.0);
    self.spider_leg3 = .init(gpa, 18, 0);
    self.spider_leg3.addBoxExpanded(-15.0, -1.0, -1.0, 16, 2, 2, var1);
    self.spider_leg3.setRotationPoint(-4.0, 15.0, 1.0);
    self.spider_leg4 = .init(gpa, 18, 0);
    self.spider_leg4.addBoxExpanded(-1.0, -1.0, -1.0, 16, 2, 2, var1);
    self.spider_leg4.setRotationPoint(4.0, 15.0, 1.0);
    self.spider_leg5 = .init(gpa, 18, 0);
    self.spider_leg5.addBoxExpanded(-15.0, -1.0, -1.0, 16, 2, 2, var1);
    self.spider_leg5.setRotationPoint(-4.0, 15.0, 0.0);
    self.spider_leg6 = .init(gpa, 18, 0);
    self.spider_leg6.addBoxExpanded(-1.0, -1.0, -1.0, 16, 2, 2, var1);
    self.spider_leg6.setRotationPoint(4.0, 15.0, 0.0);
    self.spider_leg7 = .init(gpa, 18, 0);
    self.spider_leg7.addBoxExpanded(-15.0, -1.0, -1.0, 16, 2, 2, var1);
    self.spider_leg7.setRotationPoint(-4.0, 15.0, -1.0);
    self.spider_leg8 = .init(gpa, 18, 0);
    self.spider_leg8.addBoxExpanded(-1.0, -1.0, -1.0, 16, 2, 2, var1);
    self.spider_leg8.setRotationPoint(4.0, 15.0, -1.0);
    return self;
}

/// java: ModelSpider.render(FFFFFF)V
pub fn render(self: *ModelSpider, var1: f32, var2: f32, var3: f32, var4: f32, var5: f32, var6: f32) void {
    oop.virtual(ModelBase, "setRotationAngles", oop.cast(ModelBase, self), .{ var1, var2, var3, var4, var5, var6 });
    self.spider_head.render(var6);
    self.spider_neck.render(var6);
    self.spider_body.render(var6);
    self.spider_leg1.render(var6);
    self.spider_leg2.render(var6);
    self.spider_leg3.render(var6);
    self.spider_leg4.render(var6);
    self.spider_leg5.render(var6);
    self.spider_leg6.render(var6);
    self.spider_leg7.render(var6);
    self.spider_leg8.render(var6);
}

/// java: ModelSpider.setRotationAngles(FFFFFF)V
pub fn setRotationAngles(self: *ModelSpider, var1: f32, var2: f32, _: f32, var4: f32, var5: f32, _: f32) void {
    self.spider_head.rotate_angle_y = var4 / (@as(f32, 180.0) / pi_f);
    self.spider_head.rotate_angle_x = var5 / (@as(f32, 180.0) / pi_f);
    const var7: f32 = pi_f * 0.25;
    self.spider_leg1.rotate_angle_z = -var7;
    self.spider_leg2.rotate_angle_z = var7;
    self.spider_leg3.rotate_angle_z = -var7 * 0.74;
    self.spider_leg4.rotate_angle_z = var7 * 0.74;
    self.spider_leg5.rotate_angle_z = -var7 * 0.74;
    self.spider_leg6.rotate_angle_z = var7 * 0.74;
    self.spider_leg7.rotate_angle_z = -var7;
    self.spider_leg8.rotate_angle_z = var7;
    const var8: f32 = -0.0;
    const var9: f32 = pi_f * 0.125;
    self.spider_leg1.rotate_angle_y = var9 * 2.0 + var8;
    self.spider_leg2.rotate_angle_y = -var9 * 2.0 - var8;
    self.spider_leg3.rotate_angle_y = var9 * 1.0 + var8;
    self.spider_leg4.rotate_angle_y = -var9 * 1.0 - var8;
    self.spider_leg5.rotate_angle_y = -var9 * 1.0 + var8;
    self.spider_leg6.rotate_angle_y = var9 * 1.0 - var8;
    self.spider_leg7.rotate_angle_y = -var9 * 2.0 + var8;
    self.spider_leg8.rotate_angle_y = var9 * 2.0 - var8;
    const var10 = -(MathHelper.cos(var1 * 0.6662 * 2.0 + 0.0) * 0.4) * var2;
    const var11 = -(MathHelper.cos(var1 * 0.6662 * 2.0 + pi_f) * 0.4) * var2;
    const var12 = -(MathHelper.cos(var1 * 0.6662 * 2.0 + pi_f * 0.5) * 0.4) * var2;
    const var13 = -(MathHelper.cos(var1 * 0.6662 * 2.0 + pi_f * 3.0 / 2.0) * 0.4) * var2;
    const var14 = @abs(MathHelper.sin(var1 * 0.6662 + 0.0) * 0.4) * var2;
    const var15 = @abs(MathHelper.sin(var1 * 0.6662 + pi_f) * 0.4) * var2;
    const var16 = @abs(MathHelper.sin(var1 * 0.6662 + pi_f * 0.5) * 0.4) * var2;
    const var17 = @abs(MathHelper.sin(var1 * 0.6662 + pi_f * 3.0 / 2.0) * 0.4) * var2;
    self.spider_leg1.rotate_angle_y += var10;
    self.spider_leg2.rotate_angle_y += -var10;
    self.spider_leg3.rotate_angle_y += var11;
    self.spider_leg4.rotate_angle_y += -var11;
    self.spider_leg5.rotate_angle_y += var12;
    self.spider_leg6.rotate_angle_y += -var12;
    self.spider_leg7.rotate_angle_y += var13;
    self.spider_leg8.rotate_angle_y += -var13;
    self.spider_leg1.rotate_angle_z += var14;
    self.spider_leg2.rotate_angle_z += -var14;
    self.spider_leg3.rotate_angle_z += var15;
    self.spider_leg4.rotate_angle_z += -var15;
    self.spider_leg5.rotate_angle_z += var16;
    self.spider_leg6.rotate_angle_z += -var16;
    self.spider_leg7.rotate_angle_z += var17;
    self.spider_leg8.rotate_angle_z += -var17;
}
