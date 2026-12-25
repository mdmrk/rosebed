const std = @import("std");

const java = @import("java");

const oop = java.oop;

const ModelQuadruped = @import("ModelQuadruped.zig");
const ModelRenderer = @import("ModelRenderer.zig");

const ModelCow = @This();
const pi_f: f32 = @floatCast(std.math.pi);

pub const Base = ModelQuadruped;

base: ModelQuadruped,
udders: ModelRenderer,
horn1: ModelRenderer,
horn2: ModelRenderer,

/// java: ModelCow.<init>()V
pub fn init(gpa: std.mem.Allocator) ModelCow {
    var self: ModelCow = .{ .base = .init(gpa, 12, 0.0), .udders = undefined, .horn1 = undefined, .horn2 = undefined };
    self.base.base.kind = .model_cow;
    const quadruped = &self.base;
    quadruped.head = .init(gpa, 0, 0);
    quadruped.head.addBoxExpanded(-4.0, -4.0, -6.0, 8, 8, 6, 0.0);
    quadruped.head.setRotationPoint(0.0, 4.0, -8.0);
    self.horn1 = .init(gpa, 22, 0);
    self.horn1.addBoxExpanded(-4.0, -5.0, -4.0, 1, 3, 1, 0.0);
    self.horn1.setRotationPoint(0.0, 3.0, -7.0);
    self.horn2 = .init(gpa, 22, 0);
    self.horn2.addBoxExpanded(3.0, -5.0, -4.0, 1, 3, 1, 0.0);
    self.horn2.setRotationPoint(0.0, 3.0, -7.0);
    self.udders = .init(gpa, 52, 0);
    self.udders.addBoxExpanded(-2.0, -3.0, 0.0, 4, 6, 2, 0.0);
    self.udders.setRotationPoint(0.0, 14.0, 6.0);
    self.udders.rotate_angle_x = pi_f * 0.5;
    quadruped.body = .init(gpa, 18, 4);
    quadruped.body.addBoxExpanded(-6.0, -10.0, -7.0, 12, 18, 10, 0.0);
    quadruped.body.setRotationPoint(0.0, 5.0, 2.0);
    quadruped.leg1.rotation_point_x -= 1.0;
    quadruped.leg2.rotation_point_x += 1.0;
    quadruped.leg1.rotation_point_z += 0.0;
    quadruped.leg2.rotation_point_z += 0.0;
    quadruped.leg3.rotation_point_x -= 1.0;
    quadruped.leg4.rotation_point_x += 1.0;
    quadruped.leg3.rotation_point_z -= 1.0;
    quadruped.leg4.rotation_point_z -= 1.0;
    return self;
}

/// java: ModelCow.render(FFFFFF)V
pub fn render(self: *ModelCow, var1: f32, var2: f32, var3: f32, var4: f32, var5: f32, var6: f32) void {
    oop.super(ModelCow, "render", self, .{ var1, var2, var3, var4, var5, var6 });
    self.horn1.render(var6);
    self.horn2.render(var6);
    self.udders.render(var6);
}

/// java: ModelCow.setRotationAngles(FFFFFF)V
pub fn setRotationAngles(self: *ModelCow, var1: f32, var2: f32, var3: f32, var4: f32, var5: f32, var6: f32) void {
    oop.super(ModelCow, "setRotationAngles", self, .{ var1, var2, var3, var4, var5, var6 });
    self.horn1.rotate_angle_y = self.base.head.rotate_angle_y;
    self.horn1.rotate_angle_x = self.base.head.rotate_angle_x;
    self.horn2.rotate_angle_y = self.base.head.rotate_angle_y;
    self.horn2.rotate_angle_x = self.base.head.rotate_angle_x;
}
