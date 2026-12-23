const std = @import("std");

const java = @import("java");

const IStatType = @import("IStatType.zig");
const StatBase = @import("StatBase.zig");

const StatTypeTime = @This();

const vtable: IStatType.VTable = .{ .func_27192_a = call };
const object: StatTypeTime = .{};
pub const instance: IStatType = .{ .ptr = &object, .vtable = &vtable };

/// java: StatTypeTime.<init>()V
pub fn init() StatTypeTime {
    return .{};
}

fn call(ptr: *const anyopaque, gpa: std.mem.Allocator, value: i32) std.mem.Allocator.Error![]u8 {
    return func_27192_a(@ptrCast(ptr), gpa, value);
}

/// java: StatTypeTime.func_27192_a(I)Ljava/lang/String;
pub fn func_27192_a(_: *const StatTypeTime, gpa: std.mem.Allocator, value: i32) std.mem.Allocator.Error![]u8 {
    const seconds = @as(f64, @floatFromInt(value)) / 20.0;
    const minutes = seconds / 60.0;
    const hours = minutes / 60.0;
    const days = hours / 24.0;
    const years = days / 365.0;
    if (years > 0.5) return withUnit(gpa, years, " y");
    if (days > 0.5) return withUnit(gpa, days, " d");
    if (hours > 0.5) return withUnit(gpa, hours, " h");
    if (minutes > 0.5) return withUnit(gpa, minutes, " m");
    const text = try java.FloatingDecimal.toString(gpa, seconds);
    defer gpa.free(text);
    return std.mem.concat(gpa, u8, &.{ text, " s" });
}

fn withUnit(gpa: std.mem.Allocator, value: f64, unit: []const u8) std.mem.Allocator.Error![]u8 {
    const number = try StatBase.func_27081_j().format(gpa, value);
    defer gpa.free(number);
    return std.mem.concat(gpa, u8, &.{ number, unit });
}
