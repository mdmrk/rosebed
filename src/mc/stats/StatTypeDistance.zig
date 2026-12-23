const std = @import("std");

const IStatType = @import("IStatType.zig");
const StatBase = @import("StatBase.zig");

const StatTypeDistance = @This();

const vtable: IStatType.VTable = .{ .func_27192_a = call };
const object: StatTypeDistance = .{};
pub const instance: IStatType = .{ .ptr = &object, .vtable = &vtable };

/// java: StatTypeDistance.<init>()V
pub fn init() StatTypeDistance {
    return .{};
}

fn call(ptr: *const anyopaque, gpa: std.mem.Allocator, value: i32) std.mem.Allocator.Error![]u8 {
    return func_27192_a(@ptrCast(ptr), gpa, value);
}

/// java: StatTypeDistance.func_27192_a(I)Ljava/lang/String;
pub fn func_27192_a(_: *const StatTypeDistance, gpa: std.mem.Allocator, value: i32) std.mem.Allocator.Error![]u8 {
    const metres = @as(f64, @floatFromInt(value)) / 100.0;
    const kilometres = metres / 1000.0;
    if (kilometres > 0.5) return withUnit(gpa, kilometres, " km");
    if (metres > 0.5) return withUnit(gpa, metres, " m");
    return std.fmt.allocPrint(gpa, "{d} cm", .{value});
}

fn withUnit(gpa: std.mem.Allocator, value: f64, unit: []const u8) std.mem.Allocator.Error![]u8 {
    const number = try StatBase.func_27081_j().format(gpa, value);
    defer gpa.free(number);
    return std.mem.concat(gpa, u8, &.{ number, unit });
}
