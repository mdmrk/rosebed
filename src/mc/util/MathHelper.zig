const java = @import("java");

const Math = java.Math;
const int = java.int;

/// java: MathHelper.<clinit>()V
const sin_table: [65536]f32 = blk: {
    @setEvalBranchQuota(100_000_000);
    var table: [65536]f32 = undefined;
    for (&table, 0..) |*v, i| {
        v.* = @floatCast(Math.sin(@as(f64, @floatFromInt(i)) * Math.PI * 2.0 / 65536.0));
    }
    break :blk table;
};

/// java: MathHelper.sin(F)F
pub inline fn sin(x: f32) f32 {
    return sin_table[@as(u16, @truncate(@as(u32, @bitCast(int.f2i(x * 10430.378)))))];
}

/// java: MathHelper.cos(F)F
pub inline fn cos(x: f32) f32 {
    return sin_table[@as(u16, @truncate(@as(u32, @bitCast(int.f2i(x * 10430.378 + 16384.0)))))];
}

/// java: MathHelper.sqrt_float(F)F
pub fn sqrtFloat(x: f32) f32 {
    return @floatCast(Math.sqrt(x));
}

/// java: MathHelper.sqrt_double(D)F
pub fn sqrtDouble(x: f64) f32 {
    return @floatCast(Math.sqrt(x));
}

/// java: MathHelper.floor_float(F)I
pub inline fn floorFloat(x: f32) i32 {
    const i = int.f2i(x);
    return if (x < @as(f32, @floatFromInt(i))) i -% 1 else i;
}

/// java: MathHelper.floor_double(D)I
pub inline fn floorDouble(x: f64) i32 {
    const i = int.d2i(x);
    return if (x < @as(f64, @floatFromInt(i))) i -% 1 else i;
}

/// java: MathHelper.abs(F)F
pub inline fn abs(x: f32) f32 {
    return if (x >= 0.0) x else -x;
}

/// java: MathHelper.abs_max(DD)D
pub fn absMax(a_in: f64, b_in: f64) f64 {
    var a = a_in;
    var b = b_in;
    if (a < 0.0) a = -a;
    if (b < 0.0) b = -b;
    return if (a > b) a else b;
}

/// java: MathHelper.bucketInt(II)I
pub fn bucketInt(a: i32, b: i32) i32 {
    return if (a < 0) -%int.idiv(-%a -% 1, b) -% 1 else int.idiv(a, b);
}

/// java: MathHelper.stringNullOrLengthZero(Ljava/lang/String;)Z
pub fn stringNullOrLengthZero(s: ?[]const u8) bool {
    return s == null or s.?.len == 0;
}
