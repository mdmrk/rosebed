const std = @import("std");

const ModelQuadruped = @import("ModelQuadruped.zig");

const ModelSheep2 = @This();

pub const Base = ModelQuadruped;

base: ModelQuadruped,

/// java: ModelSheep2.<init>()V
pub fn init(gpa: std.mem.Allocator) ModelSheep2 {
    var self: ModelSheep2 = .{ .base = .init(gpa, 12, 0.0) };
    self.base.base.kind = .model_sheep2;
    const quadruped = &self.base;
    quadruped.head = .init(gpa, 0, 0);
    quadruped.head.addBoxExpanded(-3.0, -4.0, -6.0, 6, 6, 8, 0.0);
    quadruped.head.setRotationPoint(0.0, 6.0, -8.0);
    quadruped.body = .init(gpa, 28, 8);
    quadruped.body.addBoxExpanded(-4.0, -10.0, -7.0, 8, 16, 6, 0.0);
    quadruped.body.setRotationPoint(0.0, 5.0, 2.0);
    return self;
}
