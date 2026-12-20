const std = @import("std");

pub fn d2i(x: f64) i32 {
    if (std.math.isNan(x)) return 0;
    if (x >= 2147483647.0) return std.math.maxInt(i32);
    if (x <= -2147483648.0) return std.math.minInt(i32);
    return @intFromFloat(x);
}

pub fn f2i(x: f32) i32 {
    return d2i(x);
}

pub fn d2l(x: f64) i64 {
    if (std.math.isNan(x)) return 0;
    if (x >= 9223372036854775807.0) return std.math.maxInt(i64);
    if (x <= -9223372036854775808.0) return std.math.minInt(i64);
    return @intFromFloat(x);
}

pub fn f2l(x: f32) i64 {
    return d2l(x);
}

pub fn i2b(x: i32) i8 {
    return @bitCast(@as(u8, @truncate(@as(u32, @bitCast(x)))));
}
pub fn i2s(x: i32) i16 {
    return @bitCast(@as(u16, @truncate(@as(u32, @bitCast(x)))));
}
pub fn i2c(x: i32) u16 {
    return @truncate(@as(u32, @bitCast(x)));
}
pub fn l2i(x: i64) i32 {
    return @truncate(x);
}

pub fn idiv(a: i32, b: i32) i32 {
    if (b == -1) return -%a;
    return @divTrunc(a, b);
}
pub fn irem(a: i32, b: i32) i32 {
    if (b == -1) return 0;
    return @rem(a, b);
}
pub fn ldiv(a: i64, b: i64) i64 {
    if (b == -1) return -%a;
    return @divTrunc(a, b);
}
pub fn lrem(a: i64, b: i64) i64 {
    if (b == -1) return 0;
    return @rem(a, b);
}

pub fn ishl(a: i32, s: i32) i32 {
    return a << @intCast(s & 31);
}
pub fn ishr(a: i32, s: i32) i32 {
    return a >> @intCast(s & 31);
}
pub fn iushr(a: i32, s: i32) i32 {
    return @bitCast(@as(u32, @bitCast(a)) >> @intCast(s & 31));
}
pub fn lshl(a: i64, s: i32) i64 {
    return a << @intCast(s & 63);
}
pub fn lshr(a: i64, s: i32) i64 {
    return a >> @intCast(s & 63);
}
pub fn lushr(a: i64, s: i32) i64 {
    return @bitCast(@as(u64, @bitCast(a)) >> @intCast(s & 63));
}
