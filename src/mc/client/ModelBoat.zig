const std = @import("std");

const ModelBase = @import("ModelBase.zig");
const ModelRenderer = @import("ModelRenderer.zig");

const ModelBoat = @This();
const pi_f: f32 = @floatCast(std.math.pi);

pub const Base = ModelBase;

base: ModelBase,
boat_sides: [5]ModelRenderer,

/// java: ModelBoat.<init>()V
pub fn init(gpa: std.mem.Allocator) ModelBoat {
    var self: ModelBoat = .{ .base = .init(.model_boat), .boat_sides = undefined };
    const sides = &self.boat_sides;
    sides[0] = .init(gpa, 0, 8);
    sides[1] = .init(gpa, 0, 0);
    sides[2] = .init(gpa, 0, 0);
    sides[3] = .init(gpa, 0, 0);
    sides[4] = .init(gpa, 0, 0);
    sides[0].addBoxExpanded(-12.0, -8.0, -3.0, 24, 16, 4, 0.0);
    sides[0].setRotationPoint(0.0, 4.0, 0.0);
    sides[1].addBoxExpanded(-10.0, -7.0, -1.0, 20, 6, 2, 0.0);
    sides[1].setRotationPoint(-11.0, 4.0, 0.0);
    sides[2].addBoxExpanded(-10.0, -7.0, -1.0, 20, 6, 2, 0.0);
    sides[2].setRotationPoint(11.0, 4.0, 0.0);
    sides[3].addBoxExpanded(-10.0, -7.0, -1.0, 20, 6, 2, 0.0);
    sides[3].setRotationPoint(0.0, 4.0, -9.0);
    sides[4].addBoxExpanded(-10.0, -7.0, -1.0, 20, 6, 2, 0.0);
    sides[4].setRotationPoint(0.0, 4.0, 9.0);
    sides[0].rotate_angle_x = pi_f * 0.5;
    sides[1].rotate_angle_y = pi_f * 3.0 / 2.0;
    sides[2].rotate_angle_y = pi_f * 0.5;
    sides[3].rotate_angle_y = pi_f;
    return self;
}

/// java: ModelBoat.render(FFFFFF)V
pub fn render(self: *ModelBoat, _: f32, _: f32, _: f32, _: f32, _: f32, var6: f32) void {
    for (&self.boat_sides) |*side| side.render(var6);
}

/// java: ModelBoat.setRotationAngles(FFFFFF)V
pub fn setRotationAngles(_: *ModelBoat, _: f32, _: f32, _: f32, _: f32, _: f32, _: f32) void {}
