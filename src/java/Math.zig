const std = @import("std");

const Random = @import("Random.zig");

const StrictMath = @import("StrictMath.zig");

pub const PI: f64 = 3.141592653589793;

const pi4: f64 = 0.7853981633974483;

fn roundHalfEven(t: f80) f80 {
    const r = @round(t);
    if (@abs(t - @trunc(t)) == 0.5 and @rem(r, 2.0) != 0) return r - std.math.sign(t);
    return r;
}

fn r80(x: f128) f80 {
    return @floatCast(x);
}

pub fn sin(x: f64) f64 {
    if (@abs(x) <= pi4) return @floatCast(@sin(@as(f80, x)));
    return StrictMath.sin(x);
}

pub fn cos(x: f64) f64 {
    if (@abs(x) <= pi4) return @floatCast(@cos(@as(f80, x)));
    return StrictMath.cos(x);
}

const ln2_x87: f80 = 0.693147180559945309417232121458176568;

pub fn log(x: f64) f64 {
    return @floatCast(r80(@as(f128, ln2_x87) * @log2(@as(f128, x))));
}

fn x87Pow(x: f64, y: f64) f64 {
    const t = r80(@as(f128, y) * @log2(@as(f128, x)));
    if (std.math.isNan(t) or std.math.isInf(t)) return std.math.nan(f64);
    const i = roundHalfEven(t);
    const f = t - i;
    // fistp stores the "integer indefinite" 0x80000000 when int(t) does not fit, which then fails the exponent check.
    const e: i32 = if (i >= -2147483648.0 and i <= 2147483647.0) @intFromFloat(i) else std.math.minInt(i32);
    const biased = @as(i64, e) + 1023;
    if (biased < 1 or biased > 2046) return std.math.nan(f64);
    const m = r80(@as(f128, r80(@exp2(@as(f128, f)) - 1.0)) + 1.0);
    return @floatCast(std.math.ldexp(m, e));
}

pub fn pow(x: f64, y: f64) f64 {
    if (y == 2.0) return x * x;
    if (0.0 > x) {
        if (!(@round(y) == y)) return StrictMath.pow(x, y);
        const odd = if (@abs(y) < 9.2e18) (@as(i64, @intFromFloat(y)) & 1) != 0 else false;
        const r = x87Pow(@abs(x), y);
        if (std.math.isNan(r)) return StrictMath.pow(x, y);
        return if (odd) -r else r;
    }
    const r = x87Pow(x, y);
    if (std.math.isNan(r)) return StrictMath.pow(x, y);
    return r;
}

pub const atan = StrictMath.atan;
pub const atan2 = StrictMath.atan2;

pub fn sqrt(x: f64) f64 {
    return @sqrt(x);
}

pub fn floor(x: f64) f64 {
    return @floor(x);
}

pub fn ceil(x: f64) f64 {
    return @ceil(x);
}

pub fn abs(x: anytype) @TypeOf(x) {
    return switch (@typeInfo(@TypeOf(x))) {
        .float => @abs(x),
        .int => if (x < 0) -%x else x,
        else => @compileError("Math.abs: unsupported type"),
    };
}

pub fn round(a: f64) i64 {
    const bits: i64 = @bitCast(a);
    const biased_exp = (bits & 0x7FF0000000000000) >> 52;
    const shift = (53 - 2 + 1023) - biased_exp;
    if ((shift & -64) == 0) {
        var r = (bits & 0x000FFFFFFFFFFFFF) | (0x000FFFFFFFFFFFFF + 1);
        if (bits < 0) r = -r;
        return ((r >> @intCast(shift)) + 1) >> 1;
    }
    return @import("int.zig").d2l(a);
}

pub fn roundf(a: f32) i32 {
    const bits: i32 = @bitCast(a);
    const biased_exp = (bits & 0x7F800000) >> 23;
    const shift = (24 - 2 + 127) - biased_exp;
    if ((shift & -32) == 0) {
        var r = (bits & 0x007FFFFF) | (0x007FFFFF + 1);
        if (bits < 0) r = -r;
        return ((r >> @intCast(shift)) + 1) >> 1;
    }
    return @import("int.zig").f2i(a);
}

pub fn max(a: anytype, b: @TypeOf(a)) @TypeOf(a) {
    if (@typeInfo(@TypeOf(a)) == .float) {
        if (std.math.isNan(a)) return a;
        if (a == 0 and b == 0) return if (std.math.signbit(a)) b else a;
    }
    return if (a >= b) a else b;
}

pub fn min(a: anytype, b: @TypeOf(a)) @TypeOf(a) {
    if (@typeInfo(@TypeOf(a)) == .float) {
        if (std.math.isNan(a)) return a;
        if (a == 0 and b == 0) return if (std.math.signbit(b)) b else a;
    }
    return if (a <= b) a else b;
}

// Java seeds this generator from the clock; whoever runs the game seeds it here.
pub var random_source: Random = .init(0);

pub fn random() f64 {
    return random_source.nextDouble();
}
