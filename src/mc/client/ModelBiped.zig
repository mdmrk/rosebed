const std = @import("std");

const java = @import("java");

const oop = java.oop;

const MathHelper = @import("../util/MathHelper.zig");
const ModelBase = @import("ModelBase.zig");
const ModelRenderer = @import("ModelRenderer.zig");

const ModelBiped = @This();
const pi_f: f32 = @floatCast(std.math.pi);

pub const Base = ModelBase;

base: ModelBase,
biped_head: ModelRenderer,
biped_headwear: ModelRenderer,
biped_body: ModelRenderer,
biped_right_arm: ModelRenderer,
biped_left_arm: ModelRenderer,
biped_right_leg: ModelRenderer,
biped_left_leg: ModelRenderer,
biped_ears: ModelRenderer,
biped_cloak: ModelRenderer,
field_1279_h: bool = false,
field_1278_i: bool = false,
is_sneak: bool = false,

/// java: ModelBiped.<init>()V
pub fn init(gpa: std.mem.Allocator) ModelBiped {
    return initExpanded(gpa, 0.0);
}

/// java: ModelBiped.<init>(F)V
pub fn initExpanded(gpa: std.mem.Allocator, var1: f32) ModelBiped {
    return initOffset(gpa, var1, 0.0);
}

/// java: ModelBiped.<init>(FF)V
pub fn initOffset(gpa: std.mem.Allocator, var1: f32, var2: f32) ModelBiped {
    var self: ModelBiped = .{
        .base = .init(.model_biped),
        .biped_head = undefined,
        .biped_headwear = undefined,
        .biped_body = undefined,
        .biped_right_arm = undefined,
        .biped_left_arm = undefined,
        .biped_right_leg = undefined,
        .biped_left_leg = undefined,
        .biped_ears = undefined,
        .biped_cloak = undefined,
    };
    self.biped_cloak = .init(gpa, 0, 0);
    self.biped_cloak.addBoxExpanded(-5.0, 0.0, -1.0, 10, 16, 1, var1);
    self.biped_ears = .init(gpa, 24, 0);
    self.biped_ears.addBoxExpanded(-3.0, -6.0, -1.0, 6, 6, 1, var1);
    self.biped_head = .init(gpa, 0, 0);
    self.biped_head.addBoxExpanded(-4.0, -8.0, -4.0, 8, 8, 8, var1);
    self.biped_head.setRotationPoint(0.0, 0.0 + var2, 0.0);
    self.biped_headwear = .init(gpa, 32, 0);
    self.biped_headwear.addBoxExpanded(-4.0, -8.0, -4.0, 8, 8, 8, var1 + 0.5);
    self.biped_headwear.setRotationPoint(0.0, 0.0 + var2, 0.0);
    self.biped_body = .init(gpa, 16, 16);
    self.biped_body.addBoxExpanded(-4.0, 0.0, -2.0, 8, 12, 4, var1);
    self.biped_body.setRotationPoint(0.0, 0.0 + var2, 0.0);
    self.biped_right_arm = .init(gpa, 40, 16);
    self.biped_right_arm.addBoxExpanded(-3.0, -2.0, -2.0, 4, 12, 4, var1);
    self.biped_right_arm.setRotationPoint(-5.0, 2.0 + var2, 0.0);
    self.biped_left_arm = .init(gpa, 40, 16);
    self.biped_left_arm.mirror = true;
    self.biped_left_arm.addBoxExpanded(-1.0, -2.0, -2.0, 4, 12, 4, var1);
    self.biped_left_arm.setRotationPoint(5.0, 2.0 + var2, 0.0);
    self.biped_right_leg = .init(gpa, 0, 16);
    self.biped_right_leg.addBoxExpanded(-2.0, 0.0, -2.0, 4, 12, 4, var1);
    self.biped_right_leg.setRotationPoint(-2.0, 12.0 + var2, 0.0);
    self.biped_left_leg = .init(gpa, 0, 16);
    self.biped_left_leg.mirror = true;
    self.biped_left_leg.addBoxExpanded(-2.0, 0.0, -2.0, 4, 12, 4, var1);
    self.biped_left_leg.setRotationPoint(2.0, 12.0 + var2, 0.0);
    return self;
}

/// java: ModelBiped.render(FFFFFF)V
pub fn render(self: *ModelBiped, var1: f32, var2: f32, var3: f32, var4: f32, var5: f32, var6: f32) void {
    oop.virtual(ModelBase, "setRotationAngles", oop.cast(ModelBase, self), .{ var1, var2, var3, var4, var5, var6 });
    self.biped_head.render(var6);
    self.biped_body.render(var6);
    self.biped_right_arm.render(var6);
    self.biped_left_arm.render(var6);
    self.biped_right_leg.render(var6);
    self.biped_left_leg.render(var6);
    self.biped_headwear.render(var6);
}

/// java: ModelBiped.setRotationAngles(FFFFFF)V
pub fn setRotationAngles(self: *ModelBiped, var1: f32, var2: f32, var3: f32, var4: f32, var5: f32, _: f32) void {
    self.biped_head.rotate_angle_y = var4 / (@as(f32, 180.0) / pi_f);
    self.biped_head.rotate_angle_x = var5 / (@as(f32, 180.0) / pi_f);
    self.biped_headwear.rotate_angle_y = self.biped_head.rotate_angle_y;
    self.biped_headwear.rotate_angle_x = self.biped_head.rotate_angle_x;
    self.biped_right_arm.rotate_angle_x = MathHelper.cos(var1 * 0.6662 + pi_f) * 2.0 * var2 * 0.5;
    self.biped_left_arm.rotate_angle_x = MathHelper.cos(var1 * 0.6662) * 2.0 * var2 * 0.5;
    self.biped_right_arm.rotate_angle_z = 0.0;
    self.biped_left_arm.rotate_angle_z = 0.0;
    self.biped_right_leg.rotate_angle_x = MathHelper.cos(var1 * 0.6662) * 1.4 * var2;
    self.biped_left_leg.rotate_angle_x = MathHelper.cos(var1 * 0.6662 + pi_f) * 1.4 * var2;
    self.biped_right_leg.rotate_angle_y = 0.0;
    self.biped_left_leg.rotate_angle_y = 0.0;
    if (self.base.is_riding) {
        self.biped_right_arm.rotate_angle_x += pi_f * -0.2;
        self.biped_left_arm.rotate_angle_x += pi_f * -0.2;
        self.biped_right_leg.rotate_angle_x = pi_f * -0.4;
        self.biped_left_leg.rotate_angle_x = pi_f * -0.4;
        self.biped_right_leg.rotate_angle_y = pi_f * 0.1;
        self.biped_left_leg.rotate_angle_y = pi_f * -0.1;
    }

    if (self.field_1279_h) {
        self.biped_left_arm.rotate_angle_x = self.biped_left_arm.rotate_angle_x * 0.5 - pi_f * 0.1;
    }

    if (self.field_1278_i) {
        self.biped_right_arm.rotate_angle_x = self.biped_right_arm.rotate_angle_x * 0.5 - pi_f * 0.1;
    }

    self.biped_right_arm.rotate_angle_y = 0.0;
    self.biped_left_arm.rotate_angle_y = 0.0;
    if (self.base.on_ground > -9990.0) {
        var var7 = self.base.on_ground;
        self.biped_body.rotate_angle_y = MathHelper.sin(MathHelper.sqrtFloat(var7) * pi_f * 2.0) * 0.2;
        self.biped_right_arm.rotation_point_z = MathHelper.sin(self.biped_body.rotate_angle_y) * 5.0;
        self.biped_right_arm.rotation_point_x = -MathHelper.cos(self.biped_body.rotate_angle_y) * 5.0;
        self.biped_left_arm.rotation_point_z = -MathHelper.sin(self.biped_body.rotate_angle_y) * 5.0;
        self.biped_left_arm.rotation_point_x = MathHelper.cos(self.biped_body.rotate_angle_y) * 5.0;
        self.biped_right_arm.rotate_angle_y += self.biped_body.rotate_angle_y;
        self.biped_left_arm.rotate_angle_y += self.biped_body.rotate_angle_y;
        self.biped_left_arm.rotate_angle_x += self.biped_body.rotate_angle_y;
        var7 = 1.0 - self.base.on_ground;
        var7 *= var7;
        var7 *= var7;
        var7 = 1.0 - var7;
        const var8 = MathHelper.sin(var7 * pi_f);
        const var9 = MathHelper.sin(self.base.on_ground * pi_f) * -(self.biped_head.rotate_angle_x - 0.7) * (12.0 / 16.0);
        self.biped_right_arm.rotate_angle_x = @floatCast(@as(f64, self.biped_right_arm.rotate_angle_x) - (@as(f64, var8) * 1.2 + @as(f64, var9)));
        self.biped_right_arm.rotate_angle_y += self.biped_body.rotate_angle_y * 2.0;
        self.biped_right_arm.rotate_angle_z = MathHelper.sin(self.base.on_ground * pi_f) * -0.4;
    }

    if (self.is_sneak) {
        self.biped_body.rotate_angle_x = 0.5;
        self.biped_right_leg.rotate_angle_x -= 0.0;
        self.biped_left_leg.rotate_angle_x -= 0.0;
        self.biped_right_arm.rotate_angle_x += 0.4;
        self.biped_left_arm.rotate_angle_x += 0.4;
        self.biped_right_leg.rotation_point_z = 4.0;
        self.biped_left_leg.rotation_point_z = 4.0;
        self.biped_right_leg.rotation_point_y = 9.0;
        self.biped_left_leg.rotation_point_y = 9.0;
        self.biped_head.rotation_point_y = 1.0;
    } else {
        self.biped_body.rotate_angle_x = 0.0;
        self.biped_right_leg.rotation_point_z = 0.0;
        self.biped_left_leg.rotation_point_z = 0.0;
        self.biped_right_leg.rotation_point_y = 12.0;
        self.biped_left_leg.rotation_point_y = 12.0;
        self.biped_head.rotation_point_y = 0.0;
    }

    self.biped_right_arm.rotate_angle_z += MathHelper.cos(var3 * 0.09) * 0.05 + 0.05;
    self.biped_left_arm.rotate_angle_z -= MathHelper.cos(var3 * 0.09) * 0.05 + 0.05;
    self.biped_right_arm.rotate_angle_x += MathHelper.sin(var3 * 0.067) * 0.05;
    self.biped_left_arm.rotate_angle_x -= MathHelper.sin(var3 * 0.067) * 0.05;
}

/// java: ModelBiped.renderEars(F)V
pub fn renderEars(self: *ModelBiped, var1: f32) void {
    self.biped_ears.rotate_angle_y = self.biped_head.rotate_angle_y;
    self.biped_ears.rotate_angle_x = self.biped_head.rotate_angle_x;
    self.biped_ears.rotation_point_x = 0.0;
    self.biped_ears.rotation_point_y = 0.0;
    self.biped_ears.render(var1);
}

/// java: ModelBiped.renderCloak(F)V
pub fn renderCloak(self: *ModelBiped, var1: f32) void {
    self.biped_cloak.render(var1);
}
