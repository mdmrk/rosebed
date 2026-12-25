const std = @import("std");

const ModelQuadruped = @import("ModelQuadruped.zig");

const ModelSheep1 = @This();

pub const Base = ModelQuadruped;

base: ModelQuadruped,

/// java: ModelSheep1.<init>()V
pub fn init(gpa: std.mem.Allocator) ModelSheep1 {
    var self: ModelSheep1 = .{ .base = .init(gpa, 12, 0.0) };
    self.base.base.kind = .model_sheep1;
    const quadruped = &self.base;
    quadruped.head = .init(gpa, 0, 0);
    quadruped.head.addBoxExpanded(-3.0, -4.0, -4.0, 6, 6, 6, 0.6);
    quadruped.head.setRotationPoint(0.0, 6.0, -8.0);
    quadruped.body = .init(gpa, 28, 8);
    quadruped.body.addBoxExpanded(-4.0, -10.0, -7.0, 8, 16, 6, 1.75);
    quadruped.body.setRotationPoint(0.0, 5.0, 2.0);
    const var1: f32 = 0.5;
    quadruped.leg1 = .init(gpa, 0, 16);
    quadruped.leg1.addBoxExpanded(-2.0, 0.0, -2.0, 4, 6, 4, var1);
    quadruped.leg1.setRotationPoint(-3.0, 12.0, 7.0);
    quadruped.leg2 = .init(gpa, 0, 16);
    quadruped.leg2.addBoxExpanded(-2.0, 0.0, -2.0, 4, 6, 4, var1);
    quadruped.leg2.setRotationPoint(3.0, 12.0, 7.0);
    quadruped.leg3 = .init(gpa, 0, 16);
    quadruped.leg3.addBoxExpanded(-2.0, 0.0, -2.0, 4, 6, 4, var1);
    quadruped.leg3.setRotationPoint(-3.0, 12.0, -5.0);
    quadruped.leg4 = .init(gpa, 0, 16);
    quadruped.leg4.addBoxExpanded(-2.0, 0.0, -2.0, 4, 6, 4, var1);
    quadruped.leg4.setRotationPoint(3.0, 12.0, -5.0);
    return self;
}
