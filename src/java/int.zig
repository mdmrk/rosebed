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

// The zero of every BMP block of decimal digits, as of Java 8 (Unicode 6.2).
const decimal_zeros = [_]u21{ 0x30, 0x660, 0x6f0, 0x7c0, 0x966, 0x9e6, 0xa66, 0xae6, 0xb66, 0xbe6, 0xc66, 0xce6, 0xd66, 0xe50, 0xed0, 0xf20, 0x1040, 0x1090, 0x17e0, 0x1810, 0x1946, 0x19d0, 0x1a80, 0x1a90, 0x1b50, 0x1bb0, 0x1c40, 0x1c50, 0xa620, 0xa8d0, 0xa900, 0xa9d0, 0xaa50, 0xabf0, 0xff10 };

/// Long.parseLong(String), with the digits parseInt takes.
pub fn parseLong(s: []const u8) error{NumberFormat}!i64 {
    const negative = s.len > 0 and s[0] == '-';
    const body = if (s.len > 0 and (s[0] == '-' or s[0] == '+')) s[1..] else s;
    if (body.len == 0) return error.NumberFormat;
    var chars = (std.unicode.Wtf8View.init(body) catch return error.NumberFormat).iterator();
    var value: i128 = 0;
    while (chars.nextCodepoint()) |c| {
        const digit: i128 = for (decimal_zeros) |zero| {
            if (c >= zero and c <= zero + 9) break c - zero;
        } else return error.NumberFormat;
        value = value * 10 + digit;
        if (value > 0x8000000000000000) return error.NumberFormat;
    }
    if (negative) value = -value;
    return std.math.cast(i64, value) orelse error.NumberFormat;
}

/// Integer.parseInt(String): an optional sign, then decimal digits of any script in the BMP.
pub fn parseInt(s: []const u8) error{NumberFormat}!i32 {
    const negative = s.len > 0 and s[0] == '-';
    const body = if (s.len > 0 and (s[0] == '-' or s[0] == '+')) s[1..] else s;
    if (body.len == 0) return error.NumberFormat;
    var chars = (std.unicode.Wtf8View.init(body) catch return error.NumberFormat).iterator();
    var value: i64 = 0;
    while (chars.nextCodepoint()) |c| {
        const digit: i64 = for (decimal_zeros) |zero| {
            if (c >= zero and c <= zero + 9) break c - zero;
        } else return error.NumberFormat;
        value = value * 10 + digit;
        if (value > 0x80000000) return error.NumberFormat;
    }
    if (negative) value = -value;
    return std.math.cast(i32, value) orelse error.NumberFormat;
}
