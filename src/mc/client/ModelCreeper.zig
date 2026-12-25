const std = @import("std");

const java = @import("java");

const oop = java.oop;

const MathHelper = @import("../util/MathHelper.zig");
const ModelBase = @import("ModelBase.zig");
const ModelRenderer = @import("ModelRenderer.zig");

const ModelCreeper = @This();
const pi_f: f32 = @floatCast(std.math.pi);

pub const Base = ModelBase;

base: ModelBase,
head: ModelRenderer,
field_1270_b: ModelRenderer,
body: ModelRenderer,
leg1: ModelRenderer,
leg2: ModelRenderer,
leg3: ModelRenderer,
leg4: ModelRenderer,

/// java: ModelCreeper.<init>()V
pub fn init(gpa: std.mem.Allocator) ModelCreeper {
    return initExpanded(gpa, 0.0);
}

/// java: ModelCreeper.<init>(F)V
pub fn initExpanded(gpa: std.mem.Allocator, var1: f32) ModelCreeper {
    var self: ModelCreeper = .{
        .base = .init(.model_creeper),
        .head = undefined,
        .field_1270_b = undefined,
        .body = undefined,
        .leg1 = undefined,
        .leg2 = undefined,
        .leg3 = undefined,
        .leg4 = undefined,
    };
    self.head = .init(gpa, 0, 0);
    self.head.addBoxExpanded(-4.0, -8.0, -4.0, 8, 8, 8, var1);
    self.head.setRotationPoint(0.0, 4.0, 0.0);
    self.field_1270_b = .init(gpa, 32, 0);
    self.field_1270_b.addBoxExpanded(-4.0, -8.0, -4.0, 8, 8, 8, var1 + 0.5);
    self.field_1270_b.setRotationPoint(0.0, 4.0, 0.0);
    self.body = .init(gpa, 16, 16);
    self.body.addBoxExpanded(-4.0, 0.0, -2.0, 8, 12, 4, var1);
    self.body.setRotationPoint(0.0, 4.0, 0.0);
    self.leg1 = .init(gpa, 0, 16);
    self.leg1.addBoxExpanded(-2.0, 0.0, -2.0, 4, 6, 4, var1);
    self.leg1.setRotationPoint(-2.0, 16.0, 4.0);
    self.leg2 = .init(gpa, 0, 16);
    self.leg2.addBoxExpanded(-2.0, 0.0, -2.0, 4, 6, 4, var1);
    self.leg2.setRotationPoint(2.0, 16.0, 4.0);
    self.leg3 = .init(gpa, 0, 16);
    self.leg3.addBoxExpanded(-2.0, 0.0, -2.0, 4, 6, 4, var1);
    self.leg3.setRotationPoint(-2.0, 16.0, -4.0);
    self.leg4 = .init(gpa, 0, 16);
    self.leg4.addBoxExpanded(-2.0, 0.0, -2.0, 4, 6, 4, var1);
    self.leg4.setRotationPoint(2.0, 16.0, -4.0);
    return self;
}

/// java: ModelCreeper.render(FFFFFF)V
pub fn render(self: *ModelCreeper, var1: f32, var2: f32, var3: f32, var4: f32, var5: f32, var6: f32) void {
    oop.virtual(ModelBase, "setRotationAngles", oop.cast(ModelBase, self), .{ var1, var2, var3, var4, var5, var6 });
    self.head.render(var6);
    self.body.render(var6);
    self.leg1.render(var6);
    self.leg2.render(var6);
    self.leg3.render(var6);
    self.leg4.render(var6);
}

/// java: ModelCreeper.setRotationAngles(FFFFFF)V
pub fn setRotationAngles(self: *ModelCreeper, var1: f32, var2: f32, _: f32, var4: f32, var5: f32, _: f32) void {
    self.head.rotate_angle_y = var4 / (@as(f32, 180.0) / pi_f);
    self.head.rotate_angle_x = var5 / (@as(f32, 180.0) / pi_f);
    self.leg1.rotate_angle_x = MathHelper.cos(var1 * 0.6662) * 1.4 * var2;
    self.leg2.rotate_angle_x = MathHelper.cos(var1 * 0.6662 + pi_f) * 1.4 * var2;
    self.leg3.rotate_angle_x = MathHelper.cos(var1 * 0.6662 + pi_f) * 1.4 * var2;
    self.leg4.rotate_angle_x = MathHelper.cos(var1 * 0.6662) * 1.4 * var2;
}
