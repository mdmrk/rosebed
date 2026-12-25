const std = @import("std");

const java = @import("java");

const oop = java.oop;

const ModelBase = @import("ModelBase.zig");
const ModelRenderer = @import("ModelRenderer.zig");

const ModelSquid = @This();
const java_pi: f64 = std.math.pi;

pub const Base = ModelBase;

base: ModelBase,
squid_body: ModelRenderer,
squid_tentacles: [8]ModelRenderer,

/// java: ModelSquid.<init>()V
pub fn init(gpa: std.mem.Allocator) ModelSquid {
    var self: ModelSquid = .{ .base = .init(.model_squid), .squid_body = undefined, .squid_tentacles = undefined };
    self.squid_body = .init(gpa, 0, 0);
    self.squid_body.addBox(-6.0, -8.0, -6.0, 12, 16, 12);
    self.squid_body.rotation_point_y += 8.0;

    for (&self.squid_tentacles, 0..) |*tentacle, i| {
        tentacle.* = .init(gpa, 48, 0);
        const var2: f64 = @floatFromInt(i);
        var var3 = var2 * java_pi * 2.0 / 8.0;
        const var5 = @as(f32, @floatCast(java.Math.cos(var3))) * 5.0;
        const var6 = @as(f32, @floatCast(java.Math.sin(var3))) * 5.0;
        tentacle.addBox(-1.0, 0.0, -1.0, 2, 18, 2);
        tentacle.rotation_point_x = var5;
        tentacle.rotation_point_z = var6;
        tentacle.rotation_point_y = 15.0;
        var3 = var2 * java_pi * -2.0 / 8.0 + java_pi * 0.5;
        tentacle.rotate_angle_y = @floatCast(var3);
    }

    return self;
}

/// java: ModelSquid.setRotationAngles(FFFFFF)V
pub fn setRotationAngles(self: *ModelSquid, _: f32, _: f32, var3: f32, _: f32, _: f32, _: f32) void {
    for (&self.squid_tentacles) |*tentacle| tentacle.rotate_angle_x = var3;
}

/// java: ModelSquid.render(FFFFFF)V
pub fn render(self: *ModelSquid, var1: f32, var2: f32, var3: f32, var4: f32, var5: f32, var6: f32) void {
    oop.virtual(ModelBase, "setRotationAngles", oop.cast(ModelBase, self), .{ var1, var2, var3, var4, var5, var6 });
    self.squid_body.render(var6);

    for (&self.squid_tentacles) |*tentacle| tentacle.render(var6);
}
