const std = @import("std");

const java = @import("java");

const oop = java.oop;

const MathHelper = @import("../util/MathHelper.zig");
const ModelBiped = @import("ModelBiped.zig");

const ModelZombie = @This();
const pi_f: f32 = @floatCast(std.math.pi);

pub const Base = ModelBiped;

base: ModelBiped,

/// java: ModelZombie.<init>()V
pub fn init(gpa: std.mem.Allocator) ModelZombie {
    var self: ModelZombie = .{ .base = .init(gpa) };
    self.base.base.kind = .model_zombie;
    return self;
}

/// java: ModelZombie.setRotationAngles(FFFFFF)V
pub fn setRotationAngles(self: *ModelZombie, var1: f32, var2: f32, var3: f32, var4: f32, var5: f32, var6: f32) void {
    oop.super(ModelZombie, "setRotationAngles", self, .{ var1, var2, var3, var4, var5, var6 });
    const biped = &self.base;
    const on_ground = biped.base.on_ground;
    const var7 = MathHelper.sin(on_ground * pi_f);
    const var8 = MathHelper.sin((1.0 - (1.0 - on_ground) * (1.0 - on_ground)) * pi_f);
    biped.biped_right_arm.rotate_angle_z = 0.0;
    biped.biped_left_arm.rotate_angle_z = 0.0;
    biped.biped_right_arm.rotate_angle_y = -(0.1 - var7 * 0.6);
    biped.biped_left_arm.rotate_angle_y = 0.1 - var7 * 0.6;
    biped.biped_right_arm.rotate_angle_x = pi_f * -0.5;
    biped.biped_left_arm.rotate_angle_x = pi_f * -0.5;
    biped.biped_right_arm.rotate_angle_x -= var7 * 1.2 - var8 * 0.4;
    biped.biped_left_arm.rotate_angle_x -= var7 * 1.2 - var8 * 0.4;
    biped.biped_right_arm.rotate_angle_z += MathHelper.cos(var3 * 0.09) * 0.05 + 0.05;
    biped.biped_left_arm.rotate_angle_z -= MathHelper.cos(var3 * 0.09) * 0.05 + 0.05;
    biped.biped_right_arm.rotate_angle_x += MathHelper.sin(var3 * 0.067) * 0.05;
    biped.biped_left_arm.rotate_angle_x -= MathHelper.sin(var3 * 0.067) * 0.05;
}
