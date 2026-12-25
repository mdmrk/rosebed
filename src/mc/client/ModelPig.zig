const std = @import("std");

const ModelQuadruped = @import("ModelQuadruped.zig");

const ModelPig = @This();

pub const Base = ModelQuadruped;

base: ModelQuadruped,

/// java: ModelPig.<init>()V
pub fn init(gpa: std.mem.Allocator) ModelPig {
    var self: ModelPig = .{ .base = .init(gpa, 6, 0.0) };
    self.base.base.kind = .model_pig;
    return self;
}

/// java: ModelPig.<init>(F)V
pub fn initExpanded(gpa: std.mem.Allocator, var1: f32) ModelPig {
    var self: ModelPig = .{ .base = .init(gpa, 6, var1) };
    self.base.base.kind = .model_pig;
    return self;
}
