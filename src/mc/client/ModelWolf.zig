const std = @import("std");

const java = @import("java");

const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityWolf = @import("../entity/EntityWolf.zig");
const MathHelper = @import("../util/MathHelper.zig");
const ModelBase = @import("ModelBase.zig");
const ModelRenderer = @import("ModelRenderer.zig");

const ModelWolf = @This();
const pi_f: f32 = @floatCast(std.math.pi);

pub const Base = ModelBase;

base: ModelBase,
wolf_head_main: ModelRenderer,
wolf_body: ModelRenderer,
wolf_leg1: ModelRenderer,
wolf_leg2: ModelRenderer,
wolf_leg3: ModelRenderer,
wolf_leg4: ModelRenderer,
wolf_right_ear: ModelRenderer,
wolf_left_ear: ModelRenderer,
wolf_snout: ModelRenderer,
wolf_tail: ModelRenderer,
wolf_mane: ModelRenderer,

/// java: ModelWolf.<init>()V
pub fn init(gpa: std.mem.Allocator) ModelWolf {
    var self: ModelWolf = .{
        .base = .init(.model_wolf),
        .wolf_head_main = undefined,
        .wolf_body = undefined,
        .wolf_leg1 = undefined,
        .wolf_leg2 = undefined,
        .wolf_leg3 = undefined,
        .wolf_leg4 = undefined,
        .wolf_right_ear = undefined,
        .wolf_left_ear = undefined,
        .wolf_snout = undefined,
        .wolf_tail = undefined,
        .wolf_mane = undefined,
    };
    const var1: f32 = 0.0;
    const var2: f32 = 13.5;
    self.wolf_head_main = .init(gpa, 0, 0);
    self.wolf_head_main.addBoxExpanded(-3.0, -3.0, -2.0, 6, 6, 4, var1);
    self.wolf_head_main.setRotationPoint(-1.0, var2, -7.0);
    self.wolf_body = .init(gpa, 18, 14);
    self.wolf_body.addBoxExpanded(-4.0, -2.0, -3.0, 6, 9, 6, var1);
    self.wolf_body.setRotationPoint(0.0, 14.0, 2.0);
    self.wolf_mane = .init(gpa, 21, 0);
    self.wolf_mane.addBoxExpanded(-4.0, -3.0, -3.0, 8, 6, 7, var1);
    self.wolf_mane.setRotationPoint(-1.0, 14.0, 2.0);
    self.wolf_leg1 = .init(gpa, 0, 18);
    self.wolf_leg1.addBoxExpanded(-1.0, 0.0, -1.0, 2, 8, 2, var1);
    self.wolf_leg1.setRotationPoint(-2.5, 16.0, 7.0);
    self.wolf_leg2 = .init(gpa, 0, 18);
    self.wolf_leg2.addBoxExpanded(-1.0, 0.0, -1.0, 2, 8, 2, var1);
    self.wolf_leg2.setRotationPoint(0.5, 16.0, 7.0);
    self.wolf_leg3 = .init(gpa, 0, 18);
    self.wolf_leg3.addBoxExpanded(-1.0, 0.0, -1.0, 2, 8, 2, var1);
    self.wolf_leg3.setRotationPoint(-2.5, 16.0, -4.0);
    self.wolf_leg4 = .init(gpa, 0, 18);
    self.wolf_leg4.addBoxExpanded(-1.0, 0.0, -1.0, 2, 8, 2, var1);
    self.wolf_leg4.setRotationPoint(0.5, 16.0, -4.0);
    self.wolf_tail = .init(gpa, 9, 18);
    self.wolf_tail.addBoxExpanded(-1.0, 0.0, -1.0, 2, 8, 2, var1);
    self.wolf_tail.setRotationPoint(-1.0, 12.0, 8.0);
    self.wolf_right_ear = .init(gpa, 16, 14);
    self.wolf_right_ear.addBoxExpanded(-3.0, -5.0, 0.0, 2, 2, 1, var1);
    self.wolf_right_ear.setRotationPoint(-1.0, var2, -7.0);
    self.wolf_left_ear = .init(gpa, 16, 14);
    self.wolf_left_ear.addBoxExpanded(1.0, -5.0, 0.0, 2, 2, 1, var1);
    self.wolf_left_ear.setRotationPoint(-1.0, var2, -7.0);
    self.wolf_snout = .init(gpa, 0, 10);
    self.wolf_snout.addBoxExpanded(-2.0, 0.0, -5.0, 3, 3, 4, var1);
    self.wolf_snout.setRotationPoint(-0.5, var2, -7.0);
    return self;
}

/// java: ModelWolf.render(FFFFFF)V
pub fn render(self: *ModelWolf, var1: f32, var2: f32, var3: f32, var4: f32, var5: f32, var6: f32) void {
    oop.super(ModelWolf, "render", self, .{ var1, var2, var3, var4, var5, var6 });
    oop.virtual(ModelBase, "setRotationAngles", &self.base, .{ var1, var2, var3, var4, var5, var6 });
    self.wolf_head_main.renderWithRotation(var6);
    self.wolf_body.render(var6);
    self.wolf_leg1.render(var6);
    self.wolf_leg2.render(var6);
    self.wolf_leg3.render(var6);
    self.wolf_leg4.render(var6);
    self.wolf_right_ear.renderWithRotation(var6);
    self.wolf_left_ear.renderWithRotation(var6);
    self.wolf_snout.renderWithRotation(var6);
    self.wolf_tail.renderWithRotation(var6);
    self.wolf_mane.render(var6);
}

/// java: ModelWolf.setLivingAnimations(LEntityLiving;FFF)V
pub fn setLivingAnimations(self: *ModelWolf, var1: *EntityLiving, var2: f32, var3: f32, var4: f32) void {
    const var5 = oop.cast(EntityWolf, var1);
    if (var5.isWolfAngry()) {
        self.wolf_tail.rotate_angle_y = 0.0;
    } else {
        self.wolf_tail.rotate_angle_y = MathHelper.cos(var2 * 0.6662) * 1.4 * var3;
    }

    if (var5.isWolfSitting()) {
        self.wolf_mane.setRotationPoint(-1.0, 16.0, -3.0);
        self.wolf_mane.rotate_angle_x = pi_f * 0.4;
        self.wolf_mane.rotate_angle_y = 0.0;
        self.wolf_body.setRotationPoint(0.0, 18.0, 0.0);
        self.wolf_body.rotate_angle_x = pi_f * 0.25;
        self.wolf_tail.setRotationPoint(-1.0, 21.0, 6.0);
        self.wolf_leg1.setRotationPoint(-2.5, 22.0, 2.0);
        self.wolf_leg1.rotate_angle_x = pi_f * 3.0 / 2.0;
        self.wolf_leg2.setRotationPoint(0.5, 22.0, 2.0);
        self.wolf_leg2.rotate_angle_x = pi_f * 3.0 / 2.0;
        self.wolf_leg3.rotate_angle_x = pi_f * 1.85;
        self.wolf_leg3.setRotationPoint(-2.49, 17.0, -4.0);
        self.wolf_leg4.rotate_angle_x = pi_f * 1.85;
        self.wolf_leg4.setRotationPoint(0.51, 17.0, -4.0);
    } else {
        self.wolf_body.setRotationPoint(0.0, 14.0, 2.0);
        self.wolf_body.rotate_angle_x = pi_f * 0.5;
        self.wolf_mane.setRotationPoint(-1.0, 14.0, -3.0);
        self.wolf_mane.rotate_angle_x = self.wolf_body.rotate_angle_x;
        self.wolf_tail.setRotationPoint(-1.0, 12.0, 8.0);
        self.wolf_leg1.setRotationPoint(-2.5, 16.0, 7.0);
        self.wolf_leg2.setRotationPoint(0.5, 16.0, 7.0);
        self.wolf_leg3.setRotationPoint(-2.5, 16.0, -4.0);
        self.wolf_leg4.setRotationPoint(0.5, 16.0, -4.0);
        self.wolf_leg1.rotate_angle_x = MathHelper.cos(var2 * 0.6662) * 1.4 * var3;
        self.wolf_leg2.rotate_angle_x = MathHelper.cos(var2 * 0.6662 + pi_f) * 1.4 * var3;
        self.wolf_leg3.rotate_angle_x = MathHelper.cos(var2 * 0.6662 + pi_f) * 1.4 * var3;
        self.wolf_leg4.rotate_angle_x = MathHelper.cos(var2 * 0.6662) * 1.4 * var3;
    }

    const var6 = var5.getInterestedAngle(var4) + var5.getShakeAngle(var4, 0.0);
    self.wolf_head_main.rotate_angle_z = var6;
    self.wolf_right_ear.rotate_angle_z = var6;
    self.wolf_left_ear.rotate_angle_z = var6;
    self.wolf_snout.rotate_angle_z = var6;
    self.wolf_mane.rotate_angle_z = var5.getShakeAngle(var4, -0.08);
    self.wolf_body.rotate_angle_z = var5.getShakeAngle(var4, -0.16);
    self.wolf_tail.rotate_angle_z = var5.getShakeAngle(var4, -0.2);
    if (var5.getWolfShaking()) {
        const var7 = oop.virtual(Entity, "getEntityBrightness", oop.cast(Entity, var1), .{var4}) * var5.getShadingWhileShaking(var4);
        ModelRenderer.GL11.glColor3f(var7, var7, var7);
    }
}

/// java: ModelWolf.setRotationAngles(FFFFFF)V
pub fn setRotationAngles(self: *ModelWolf, var1: f32, var2: f32, var3: f32, var4: f32, var5: f32, var6: f32) void {
    oop.super(ModelWolf, "setRotationAngles", self, .{ var1, var2, var3, var4, var5, var6 });
    self.wolf_head_main.rotate_angle_x = var5 / (@as(f32, 180.0) / pi_f);
    self.wolf_head_main.rotate_angle_y = var4 / (@as(f32, 180.0) / pi_f);
    self.wolf_right_ear.rotate_angle_y = self.wolf_head_main.rotate_angle_y;
    self.wolf_right_ear.rotate_angle_x = self.wolf_head_main.rotate_angle_x;
    self.wolf_left_ear.rotate_angle_y = self.wolf_head_main.rotate_angle_y;
    self.wolf_left_ear.rotate_angle_x = self.wolf_head_main.rotate_angle_x;
    self.wolf_snout.rotate_angle_y = self.wolf_head_main.rotate_angle_y;
    self.wolf_snout.rotate_angle_x = self.wolf_head_main.rotate_angle_x;
    self.wolf_tail.rotate_angle_x = var3;
}
