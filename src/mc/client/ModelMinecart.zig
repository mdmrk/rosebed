const std = @import("std");

const ModelBase = @import("ModelBase.zig");
const ModelRenderer = @import("ModelRenderer.zig");

const ModelMinecart = @This();
const pi_f: f32 = @floatCast(std.math.pi);

pub const Base = ModelBase;

base: ModelBase,
// Java's array has a seventh slot that stays null and is never read.
side_models: [6]ModelRenderer,

/// java: ModelMinecart.<init>()V
pub fn init(gpa: std.mem.Allocator) ModelMinecart {
    var self: ModelMinecart = .{ .base = .init(.model_minecart), .side_models = undefined };
    const sides = &self.side_models;
    sides[0] = .init(gpa, 0, 10);
    sides[1] = .init(gpa, 0, 0);
    sides[2] = .init(gpa, 0, 0);
    sides[3] = .init(gpa, 0, 0);
    sides[4] = .init(gpa, 0, 0);
    sides[5] = .init(gpa, 44, 10);
    sides[0].addBoxExpanded(-10.0, -8.0, -1.0, 20, 16, 2, 0.0);
    sides[0].setRotationPoint(0.0, 4.0, 0.0);
    sides[5].addBoxExpanded(-9.0, -7.0, -1.0, 18, 14, 1, 0.0);
    sides[5].setRotationPoint(0.0, 4.0, 0.0);
    sides[1].addBoxExpanded(-8.0, -9.0, -1.0, 16, 8, 2, 0.0);
    sides[1].setRotationPoint(-9.0, 4.0, 0.0);
    sides[2].addBoxExpanded(-8.0, -9.0, -1.0, 16, 8, 2, 0.0);
    sides[2].setRotationPoint(9.0, 4.0, 0.0);
    sides[3].addBoxExpanded(-8.0, -9.0, -1.0, 16, 8, 2, 0.0);
    sides[3].setRotationPoint(0.0, 4.0, -7.0);
    sides[4].addBoxExpanded(-8.0, -9.0, -1.0, 16, 8, 2, 0.0);
    sides[4].setRotationPoint(0.0, 4.0, 7.0);
    sides[0].rotate_angle_x = pi_f * 0.5;
    sides[1].rotate_angle_y = pi_f * 3.0 / 2.0;
    sides[2].rotate_angle_y = pi_f * 0.5;
    sides[3].rotate_angle_y = pi_f;
    sides[5].rotate_angle_x = pi_f * -0.5;
    return self;
}

/// java: ModelMinecart.render(FFFFFF)V
pub fn render(self: *ModelMinecart, _: f32, _: f32, var3: f32, _: f32, _: f32, var6: f32) void {
    self.side_models[5].rotation_point_y = 4.0 - var3;

    for (&self.side_models) |*side| side.render(var6);
}

/// java: ModelMinecart.setRotationAngles(FFFFFF)V
pub fn setRotationAngles(_: *ModelMinecart, _: f32, _: f32, _: f32, _: f32, _: f32, _: f32) void {}
