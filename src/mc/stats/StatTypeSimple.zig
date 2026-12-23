const std = @import("std");

const IStatType = @import("IStatType.zig");
const StatBase = @import("StatBase.zig");

const StatTypeSimple = @This();

const vtable: IStatType.VTable = .{ .func_27192_a = call };
const object: StatTypeSimple = .{};
pub const instance: IStatType = .{ .ptr = &object, .vtable = &vtable };

/// java: StatTypeSimple.<init>()V
pub fn init() StatTypeSimple {
    return .{};
}

fn call(ptr: *const anyopaque, gpa: std.mem.Allocator, value: i32) std.mem.Allocator.Error![]u8 {
    return func_27192_a(@ptrCast(ptr), gpa, value);
}

/// java: StatTypeSimple.func_27192_a(I)Ljava/lang/String;
pub fn func_27192_a(_: *const StatTypeSimple, gpa: std.mem.Allocator, value: i32) std.mem.Allocator.Error![]u8 {
    return StatBase.func_27083_i().format(gpa, value);
}
