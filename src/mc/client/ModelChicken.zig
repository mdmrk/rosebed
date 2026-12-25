const std = @import("std");

const java = @import("java");

const oop = java.oop;

const MathHelper = @import("../util/MathHelper.zig");
const ModelBase = @import("ModelBase.zig");
const ModelRenderer = @import("ModelRenderer.zig");

const ModelChicken = @This();
const pi_f: f32 = @floatCast(std.math.pi);

pub const Base = ModelBase;

base: ModelBase,
head: ModelRenderer,
body: ModelRenderer,
right_leg: ModelRenderer,
left_leg: ModelRenderer,
right_wing: ModelRenderer,
left_wing: ModelRenderer,
bill: ModelRenderer,
chin: ModelRenderer,

/// java: ModelChicken.<init>()V
pub fn init(gpa: std.mem.Allocator) ModelChicken {
    var self: ModelChicken = .{
        .base = .init(.model_chicken),
        .head = undefined,
        .body = undefined,
        .right_leg = undefined,
        .left_leg = undefined,
        .right_wing = undefined,
        .left_wing = undefined,
        .bill = undefined,
        .chin = undefined,
    };
    self.head = .init(gpa, 0, 0);
    self.head.addBoxExpanded(-2.0, -6.0, -2.0, 4, 6, 3, 0.0);
    self.head.setRotationPoint(0.0, 15.0, -4.0);
    self.bill = .init(gpa, 14, 0);
    self.bill.addBoxExpanded(-2.0, -4.0, -4.0, 4, 2, 2, 0.0);
    self.bill.setRotationPoint(0.0, 15.0, -4.0);
    self.chin = .init(gpa, 14, 4);
    self.chin.addBoxExpanded(-1.0, -2.0, -3.0, 2, 2, 2, 0.0);
    self.chin.setRotationPoint(0.0, 15.0, -4.0);
    self.body = .init(gpa, 0, 9);
    self.body.addBoxExpanded(-3.0, -4.0, -3.0, 6, 8, 6, 0.0);
    self.body.setRotationPoint(0.0, 16.0, 0.0);
    self.right_leg = .init(gpa, 26, 0);
    self.right_leg.addBox(-1.0, 0.0, -3.0, 3, 5, 3);
    self.right_leg.setRotationPoint(-2.0, 19.0, 1.0);
    self.left_leg = .init(gpa, 26, 0);
    self.left_leg.addBox(-1.0, 0.0, -3.0, 3, 5, 3);
    self.left_leg.setRotationPoint(1.0, 19.0, 1.0);
    self.right_wing = .init(gpa, 24, 13);
    self.right_wing.addBox(0.0, 0.0, -3.0, 1, 4, 6);
    self.right_wing.setRotationPoint(-4.0, 13.0, 0.0);
    self.left_wing = .init(gpa, 24, 13);
    self.left_wing.addBox(-1.0, 0.0, -3.0, 1, 4, 6);
    self.left_wing.setRotationPoint(4.0, 13.0, 0.0);
    return self;
}

/// java: ModelChicken.render(FFFFFF)V
pub fn render(self: *ModelChicken, var1: f32, var2: f32, var3: f32, var4: f32, var5: f32, var6: f32) void {
    oop.virtual(ModelBase, "setRotationAngles", oop.cast(ModelBase, self), .{ var1, var2, var3, var4, var5, var6 });
    self.head.render(var6);
    self.bill.render(var6);
    self.chin.render(var6);
    self.body.render(var6);
    self.right_leg.render(var6);
    self.left_leg.render(var6);
    self.right_wing.render(var6);
    self.left_wing.render(var6);
}

/// java: ModelChicken.setRotationAngles(FFFFFF)V
pub fn setRotationAngles(self: *ModelChicken, var1: f32, var2: f32, var3: f32, var4: f32, var5: f32, _: f32) void {
    self.head.rotate_angle_x = -(var5 / (@as(f32, 180.0) / pi_f));
    self.head.rotate_angle_y = var4 / (@as(f32, 180.0) / pi_f);
    self.bill.rotate_angle_x = self.head.rotate_angle_x;
    self.bill.rotate_angle_y = self.head.rotate_angle_y;
    self.chin.rotate_angle_x = self.head.rotate_angle_x;
    self.chin.rotate_angle_y = self.head.rotate_angle_y;
    self.body.rotate_angle_x = pi_f * 0.5;
    self.right_leg.rotate_angle_x = MathHelper.cos(var1 * 0.6662) * 1.4 * var2;
    self.left_leg.rotate_angle_x = MathHelper.cos(var1 * 0.6662 + pi_f) * 1.4 * var2;
    self.right_wing.rotate_angle_z = var3;
    self.left_wing.rotate_angle_z = -var3;
}
