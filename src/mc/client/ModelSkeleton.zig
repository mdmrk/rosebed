const std = @import("std");

const ModelZombie = @import("ModelZombie.zig");

const ModelSkeleton = @This();

pub const Base = ModelZombie;

base: ModelZombie,

/// java: ModelSkeleton.<init>()V
pub fn init(gpa: std.mem.Allocator) ModelSkeleton {
    var self: ModelSkeleton = .{ .base = .init(gpa) };
    const biped = &self.base.base;
    biped.base.kind = .model_skeleton;
    const var1: f32 = 0.0;
    biped.biped_right_arm = .init(gpa, 40, 16);
    biped.biped_right_arm.addBoxExpanded(-1.0, -2.0, -1.0, 2, 12, 2, var1);
    biped.biped_right_arm.setRotationPoint(-5.0, 2.0, 0.0);
    biped.biped_left_arm = .init(gpa, 40, 16);
    biped.biped_left_arm.mirror = true;
    biped.biped_left_arm.addBoxExpanded(-1.0, -2.0, -1.0, 2, 12, 2, var1);
    biped.biped_left_arm.setRotationPoint(5.0, 2.0, 0.0);
    biped.biped_right_leg = .init(gpa, 0, 16);
    biped.biped_right_leg.addBoxExpanded(-1.0, 0.0, -1.0, 2, 12, 2, var1);
    biped.biped_right_leg.setRotationPoint(-2.0, 12.0, 0.0);
    biped.biped_left_leg = .init(gpa, 0, 16);
    biped.biped_left_leg.mirror = true;
    biped.biped_left_leg.addBoxExpanded(-1.0, 0.0, -1.0, 2, 12, 2, var1);
    biped.biped_left_leg.setRotationPoint(2.0, 12.0, 0.0);
    return self;
}
