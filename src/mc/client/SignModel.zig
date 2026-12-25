const std = @import("std");

const ModelRenderer = @import("ModelRenderer.zig");

const SignModel = @This();

sign_board: ModelRenderer,
sign_stick: ModelRenderer,

/// java: SignModel.<init>()V
pub fn init(gpa: std.mem.Allocator) SignModel {
    var self: SignModel = .{ .sign_board = .init(gpa, 0, 0), .sign_stick = undefined };
    self.sign_board.addBoxExpanded(-12.0, -14.0, -1.0, 24, 12, 2, 0.0);
    self.sign_stick = .init(gpa, 0, 14);
    self.sign_stick.addBoxExpanded(-1.0, -2.0, -1.0, 2, 14, 2, 0.0);
    return self;
}

/// java: SignModel.func_887_a()V
pub fn renderSign(self: *SignModel) void {
    self.sign_board.render(@as(f32, 1.0) / 16.0);
    self.sign_stick.render(@as(f32, 1.0) / 16.0);
}
