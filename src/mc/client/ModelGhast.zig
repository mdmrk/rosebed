const std = @import("std");

const java = @import("java");

const oop = java.oop;

const MathHelper = @import("../util/MathHelper.zig");
const ModelBase = @import("ModelBase.zig");
const ModelRenderer = @import("ModelRenderer.zig");

const ModelGhast = @This();

pub const Base = ModelBase;

base: ModelBase,
body: ModelRenderer,
tentacles: [9]ModelRenderer,

/// java: ModelGhast.<init>()V
pub fn init(gpa: std.mem.Allocator) ModelGhast {
    var self: ModelGhast = .{ .base = .init(.model_ghast), .body = undefined, .tentacles = undefined };
    self.body = .init(gpa, 0, 0);
    self.body.addBox(-8.0, -8.0, -8.0, 16, 16, 16);
    self.body.rotation_point_y += 8.0;
    var random: java.Random = .init(1660);

    for (&self.tentacles, 0..) |*tentacle, i| {
        const var3: i32 = @intCast(i);
        tentacle.* = .init(gpa, 0, 0);
        const column: f32 = @floatFromInt(@rem(var3, 3));
        const odd_row: f32 = @floatFromInt(@rem(@divTrunc(var3, 3), 2));
        const row: f32 = @floatFromInt(@divTrunc(var3, 3));
        const var4 = ((column - odd_row * 0.5 + 0.25) / 2.0 * 2.0 - 1.0) * 5.0;
        const var5 = (row / 2.0 * 2.0 - 1.0) * 5.0;
        const var6 = random.nextIntBound(7) + 8;
        tentacle.addBox(-1.0, 0.0, -1.0, 2, var6, 2);
        tentacle.rotation_point_x = var4;
        tentacle.rotation_point_z = var5;
        tentacle.rotation_point_y = 15.0;
    }

    return self;
}

/// java: ModelGhast.setRotationAngles(FFFFFF)V
pub fn setRotationAngles(self: *ModelGhast, _: f32, _: f32, var3: f32, _: f32, _: f32, _: f32) void {
    for (&self.tentacles, 0..) |*tentacle, i| {
        tentacle.rotate_angle_x = 0.2 * MathHelper.sin(var3 * 0.3 + @as(f32, @floatFromInt(i))) + 0.4;
    }
}

/// java: ModelGhast.render(FFFFFF)V
pub fn render(self: *ModelGhast, var1: f32, var2: f32, var3: f32, var4: f32, var5: f32, var6: f32) void {
    oop.virtual(ModelBase, "setRotationAngles", oop.cast(ModelBase, self), .{ var1, var2, var3, var4, var5, var6 });
    self.body.render(var6);

    for (&self.tentacles) |*tentacle| tentacle.render(var6);
}
