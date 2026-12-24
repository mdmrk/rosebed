const std = @import("std");

const exp_shift = 52;
const fract_hob: u64 = 1 << exp_shift;

const pow5: [27]i64 = blk: {
    var t: [27]i64 = undefined;
    t[0] = 1;
    for (1..27) |i| t[i] = t[i - 1] * 5;
    break :blk t;
};

const Digits = struct {
    buf: [26]u8 = undefined,
    n: usize = 0,
    dec_exponent: i32 = 0,

    fn append(d: *Digits, q: u8) void {
        d.buf[d.n] = '0' + q;
        d.n += 1;
    }

    fn roundup(d: *Digits) void {
        var i = d.n - 1;
        while (d.buf[i] == '9' and i > 0) : (i -= 1) d.buf[i] = '0';
        if (d.buf[i] == '9') {
            d.dec_exponent += 1;
            d.buf[0] = '1';
            return;
        }
        d.buf[i] += 1;
    }
};

// Bits of 5^n, the way JDK 8 estimates them (0 for n = 0, 3n past the table).
fn bitsOfPow5(n: i32) i32 {
    if (n == 0) return 0;
    if (n >= pow5.len) return n * 3;
    return 64 - @as(i32, @clz(pow5[@intCast(n)]));
}

fn estimateDecExp(fract_bits: u64, bin_exp: i32) i32 {
    const d2: f64 = @bitCast((@as(u64, 1023) << exp_shift) | (fract_bits & (fract_hob - 1)));
    return @floor((d2 - 1.5) * 0.289529654 + 0.176091259 + @as(f64, @floatFromInt(bin_exp)) * 0.301029995663981);
}

fn developLongDigits(value: i64, insignificant: usize) Digits {
    var v = value;
    var d: Digits = .{};
    if (insignificant != 0) {
        const pow10 = pow5[insignificant] << @intCast(insignificant);
        const residue = @rem(v, pow10);
        v = @divTrunc(v, pow10);
        d.dec_exponent += @intCast(insignificant);
        if (residue >= (pow10 >> 1)) v += 1;
    }
    while (@rem(v, 10) == 0) : (d.dec_exponent += 1) v = @divTrunc(v, 10);
    const text = std.fmt.bufPrint(&d.buf, "{d}", .{v}) catch unreachable;
    d.n = text.len;
    d.dec_exponent += @intCast(text.len);
    return d;
}

const Scales = struct { b2: i32, b5: i32, s2: i32, s5: i32, m2: i32, m5: i32 };

fn generate(comptime Int: type, fract_bits: u64, sc: Scales, dec_exp_in: i32) Digits {
    const scale = struct {
        fn of(factor: Int, p5: i32, p2: i32) Int {
            var x = factor;
            for (0..@intCast(p5)) |_| x *%= 5;
            return x << @intCast(p2);
        }
    }.of;
    const big = @bitSizeOf(Int) > 64;
    var dec_exp = dec_exp_in;
    var d: Digits = .{};
    var b = scale(@intCast(fract_bits), sc.b5, sc.b2);
    const s = scale(1, sc.s5, sc.s2);
    var m = scale(1, sc.m5, sc.m2);
    const tens = s *% 10;
    var low = false;
    var high = false;
    var first = true;
    while (first or (!low and !high)) {
        var q: u8 = 0;
        if (big) {
            while (b >= s) : (q += 1) b -= s;
        } else {
            q = @intCast(@divTrunc(b, s));
            b = @rem(b, s);
        }
        b *%= 10;
        m *%= 10;
        if (first or m > 0) {
            low = b < m;
            // The big-integer path of JDK 8 also stops on equality.
            high = if (big) b +% m >= tens else b +% m > tens;
        } else {
            low = true;
            high = true;
        }
        if (first) {
            first = false;
            if (q == 0 and !high) dec_exp -= 1 else d.append(q);
            // E-form always gets a second digit.
            if (dec_exp < -3 or dec_exp >= 8) {
                high = false;
                low = false;
            }
        } else d.append(q);
    }
    d.dec_exponent = dec_exp + 1;
    if (high) {
        // Wraps back for a `b` whose double does not fit, as in Java.
        const order = if (big) std.math.order(b << 1, tens) else std.math.order((b << 1) -% tens, 0);
        if (!low or order == .gt or (order == .eq and d.buf[d.n - 1] & 1 != 0)) d.roundup();
    }
    return d;
}

fn dtoa(bin_exp: i32, fract_bits: u64, n_significant_bits: i32) Digits {
    const tail_zeros: i32 = @ctz(fract_bits);
    const n_fract_bits = exp_shift + 1 - tail_zeros;
    const n_tiny_bits = @max(0, n_fract_bits - bin_exp - 1);
    if (bin_exp <= 62 and bin_exp >= -21 and n_tiny_bits == 0) {
        const p = bin_exp - n_significant_bits - 1;
        const insignificant: usize = if (p > 1) std.math.log10_int(@as(u64, 1) << @intCast(p)) else 0;
        const v = if (bin_exp >= exp_shift) fract_bits << @intCast(bin_exp - exp_shift) else fract_bits >> @intCast(exp_shift - bin_exp);
        return developLongDigits(@intCast(v), insignificant);
    }
    const dec_exp = estimateDecExp(fract_bits, bin_exp);
    var sc: Scales = undefined;
    sc.b5 = @max(0, -dec_exp);
    sc.b2 = sc.b5 + n_tiny_bits + bin_exp;
    sc.s5 = @max(0, dec_exp);
    sc.s2 = sc.s5 + n_tiny_bits;
    sc.m5 = sc.b5;
    sc.m2 = sc.b2 - n_significant_bits;
    sc.b2 -= n_fract_bits - 1;
    const common = @min(sc.b2, sc.s2);
    sc.b2 -= common;
    sc.s2 -= common;
    sc.m2 -= common;
    if (n_fract_bits == 1) sc.m2 -= 1;
    if (sc.m2 < 0) {
        sc.b2 -= sc.m2;
        sc.s2 -= sc.m2;
        sc.m2 = 0;
    }
    const fract = fract_bits >> @intCast(tail_zeros);
    const b_bits = n_fract_bits + sc.b2 + bitsOfPow5(sc.b5);
    const ten_s_bits = sc.s2 + 1 + bitsOfPow5(sc.s5 + 1);
    if (b_bits < 32 and ten_s_bits < 32) return generate(i32, fract, sc, dec_exp);
    if (b_bits < 64 and ten_s_bits < 64) return generate(i64, fract, sc, dec_exp);
    const bits = @max(b_bits, ten_s_bits) + 8;
    inline for (.{ u128, u256, u512, u1024 }) |Int| {
        if (bits < @bitSizeOf(Int)) return generate(Int, fract, sc, dec_exp);
    }
    return generate(u2560, fract, sc, dec_exp);
}

fn digitsOf(value: anytype) Digits {
    const F = @TypeOf(value);
    const mantissa_bits = std.math.floatMantissaBits(F);
    const Bits = @Int(.unsigned, @bitSizeOf(F));
    const bits: Bits = @bitCast(@abs(value));
    var fract: u64 = bits & ((@as(Bits, 1) << mantissa_bits) - 1);
    var bin_exp: i32 = @intCast(bits >> mantissa_bits);
    var n_significant_bits: i32 = mantissa_bits + 1;
    if (bin_exp == 0) {
        n_significant_bits = 64 - @as(i32, @clz(fract));
        const shift = mantissa_bits + 1 - n_significant_bits;
        fract <<= @intCast(shift);
        bin_exp = 1 - shift;
    } else fract |= @as(u64, 1) << mantissa_bits;
    return dtoa(bin_exp - std.math.floatExponentMax(F), fract << (exp_shift - mantissa_bits), n_significant_bits);
}

// Float.parseFloat(String): the grammar of JDK 8, rounded once to f32.
pub fn parseFloat(s: []const u8) error{NumberFormat}!f32 {
    var start: usize = 0;
    var end = s.len;
    while (start < end and s[start] <= ' ') start += 1;
    while (end > start and s[end - 1] <= ' ') end -= 1;
    const signed = s[start..end];
    var body = signed;
    if (body.len > 0 and (body[0] == '+' or body[0] == '-')) body = body[1..];
    if (std.mem.eql(u8, body, "NaN")) return std.math.nan(f32);
    if (std.mem.eql(u8, body, "Infinity")) return if (signed[0] == '-') -std.math.inf(f32) else std.math.inf(f32);

    const hex = body.len > 1 and body[0] == '0' and (body[1] == 'x' or body[1] == 'X');
    var i: usize = if (hex) 2 else 0;
    var digits: usize = 0;
    var dot = false;
    while (i < body.len) : (i += 1) {
        const c = body[i];
        if (if (hex) std.ascii.isHex(c) else std.ascii.isDigit(c)) {
            digits += 1;
        } else if (c == '.' and !dot) {
            dot = true;
        } else break;
    }
    if (digits == 0) return error.NumberFormat;
    const exponent: u8 = if (hex) 'p' else 'e';
    if (i < body.len and std.ascii.toLower(body[i]) == exponent) {
        i += 1;
        if (i < body.len and (body[i] == '+' or body[i] == '-')) i += 1;
        const first = i;
        while (i < body.len and std.ascii.isDigit(body[i])) i += 1;
        if (i == first) return error.NumberFormat;
    } else if (hex) return error.NumberFormat;
    const number_end = i;
    if (i < body.len and (std.ascii.toLower(body[i]) == 'f' or std.ascii.toLower(body[i]) == 'd')) i += 1;
    if (i != body.len) return error.NumberFormat;
    const number = signed[0 .. signed.len - (body.len - number_end)];
    return std.fmt.parseFloat(f32, number) catch error.NumberFormat;
}

// Double.toString and Float.toString of JDK 8, digit for digit.
pub fn toString(gpa: std.mem.Allocator, value: anytype) std.mem.Allocator.Error![]u8 {
    if (std.math.isNan(value)) return gpa.dupe(u8, "NaN");
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(gpa);
    if (std.math.signbit(value)) try out.append(gpa, '-');
    if (std.math.isInf(value)) {
        try out.appendSlice(gpa, "Infinity");
    } else if (value == 0) {
        try out.appendSlice(gpa, "0.0");
    } else {
        const d = digitsOf(value);
        const digits = d.buf[0..d.n];
        const e = d.dec_exponent;
        if (e > 0 and e < 8) {
            const int_len: usize = @intCast(e);
            const copied = @min(d.n, int_len);
            try out.appendSlice(gpa, digits[0..copied]);
            try out.appendNTimes(gpa, '0', int_len - copied);
            try out.append(gpa, '.');
            try out.appendSlice(gpa, if (copied < d.n) digits[copied..] else "0");
        } else if (e <= 0 and e > -3) {
            try out.appendSlice(gpa, "0.");
            try out.appendNTimes(gpa, '0', @intCast(-e));
            try out.appendSlice(gpa, digits);
        } else {
            try out.append(gpa, digits[0]);
            try out.append(gpa, '.');
            try out.appendSlice(gpa, if (d.n > 1) digits[1..] else "0");
            try out.print(gpa, "E{d}", .{e - 1});
        }
    }
    return out.toOwnedSlice(gpa);
}
