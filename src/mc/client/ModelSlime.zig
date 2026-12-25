const std = @import("std");

const java = @import("java");

const oop = java.oop;

const ModelBase = @import("ModelBase.zig");
const ModelRenderer = @import("ModelRenderer.zig");

const ModelSlime = @This();

pub const Base = ModelBase;

base: ModelBase,
slime_bodies: ModelRenderer,
slime_right_eye: ?ModelRenderer = null,
slime_left_eye: ?ModelRenderer = null,
slime_mouth: ?ModelRenderer = null,

/// java: ModelSlime.<init>(I)V
pub fn init(gpa: std.mem.Allocator, var1: i32) ModelSlime {
    var self: ModelSlime = .{ .base = .init(.model_slime), .slime_bodies = undefined };
    self.slime_bodies = .init(gpa, 0, var1);
    self.slime_bodies.addBox(-4.0, 16.0, -4.0, 8, 8, 8);
    if (var1 > 0) {
        self.slime_bodies = .init(gpa, 0, var1);
        self.slime_bodies.addBox(-3.0, 17.0, -3.0, 6, 6, 6);
        self.slime_right_eye = .init(gpa, 32, 0);
        self.slime_right_eye.?.addBox(-3.25, 18.0, -3.5, 2, 2, 2);
        self.slime_left_eye = .init(gpa, 32, 4);
        self.slime_left_eye.?.addBox(1.25, 18.0, -3.5, 2, 2, 2);
        self.slime_mouth = .init(gpa, 32, 8);
        self.slime_mouth.?.addBox(0.0, 21.0, -3.5, 1, 1, 1);
    }

    return self;
}

/// java: ModelSlime.setRotationAngles(FFFFFF)V
pub fn setRotationAngles(_: *ModelSlime, _: f32, _: f32, _: f32, _: f32, _: f32, _: f32) void {}

/// java: ModelSlime.render(FFFFFF)V
pub fn render(self: *ModelSlime, var1: f32, var2: f32, var3: f32, var4: f32, var5: f32, var6: f32) void {
    oop.virtual(ModelBase, "setRotationAngles", oop.cast(ModelBase, self), .{ var1, var2, var3, var4, var5, var6 });
    self.slime_bodies.render(var6);
    if (self.slime_right_eye) |*right_eye| {
        right_eye.render(var6);
        self.slime_left_eye.?.render(var6);
        self.slime_mouth.?.render(var6);
    }
}
