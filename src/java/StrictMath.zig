const std = @import("std");

inline fn hi(x: f64) i32 {
    return @bitCast(@as(u32, @truncate(@as(u64, @bitCast(x)) >> 32)));
}
inline fn lo(x: f64) u32 {
    return @truncate(@as(u64, @bitCast(x)));
}
inline fn fromWords(h: i32, l: u32) f64 {
    return @bitCast((@as(u64, @as(u32, @bitCast(h))) << 32) | l);
}
inline fn withLo(x: f64, l: u32) f64 {
    return fromWords(hi(x), l);
}
inline fn withHi(x: f64, h: i32) f64 {
    return fromWords(h, lo(x));
}

fn scalbn(x: f64, n: i32) f64 {
    return std.math.ldexp(x, n);
}

const S1 = -1.66666666666666324348e-01;
const S2 = 8.33333333332248946124e-03;
const S3 = -1.98412698298579493134e-04;
const S4 = 2.75573137070700676789e-06;
const S5 = -2.50507602534068634195e-08;
const S6 = 1.58969099521155010221e-10;

fn kernelSin(x: f64, y: f64, iy: i32) f64 {
    const ix = hi(x) & 0x7fffffff;
    if (ix < 0x3e400000) { // |x| < 2**-27
        if (@as(i32, @intFromFloat(x)) == 0) return x;
    }
    const z = x * x;
    const v = z * x;
    const r = S2 + z * (S3 + z * (S4 + z * (S5 + z * S6)));
    if (iy == 0) return x + v * (S1 + z * r);
    return x - ((z * (0.5 * y - v * r) - y) - v * S1);
}

const C1 = 4.16666666666666019037e-02;
const C2 = -1.38888888888741095749e-03;
const C3 = 2.48015872894767294178e-05;
const C4 = -2.75573143513906633035e-07;
const C5 = 2.08757232129817482790e-09;
const C6 = -1.13596475577881948265e-11;

fn kernelCos(x: f64, y: f64) f64 {
    const ix = hi(x) & 0x7fffffff;
    if (ix < 0x3e400000) {
        if (@as(i32, @intFromFloat(x)) == 0) return 1.0;
    }
    const z = x * x;
    const r = z * (C1 + z * (C2 + z * (C3 + z * (C4 + z * (C5 + z * C6)))));
    if (ix < 0x3FD33333) return 1.0 - (0.5 * z - (z * r - x * y));
    const qx: f64 = if (ix > 0x3fe90000) 0.28125 else fromWords(ix - 0x00200000, 0);
    const hz = 0.5 * z - qx;
    const a = 1.0 - qx;
    return a - (hz - (z * r - x * y));
}

const two_over_pi = [_]i32{
    0xA2F983, 0x6E4E44, 0x1529FC, 0x2757D1, 0xF534DD, 0xC0DB62,
    0x95993C, 0x439041, 0xFE5163, 0xABDEBB, 0xC561B7, 0x246E3A,
    0x424DD2, 0xE00649, 0x2EEA09, 0xD1921C, 0xFE1DEB, 0x1CB129,
    0xA73EE8, 0x8235F5, 0x2EBB44, 0x84E99C, 0x7026B4, 0x5F7E41,
    0x3991D6, 0x398353, 0x39F49C, 0x845F8B, 0xBDF928, 0x3B1FF8,
    0x97FFDE, 0x05980F, 0xEF2F11, 0x8B5A0A, 0x6D1F6D, 0x367ECF,
    0x27CB09, 0xB74F46, 0x3F669E, 0x5FEA2D, 0x7527BA, 0xC7EBE5,
    0xF17B3D, 0x0739F7, 0x8A5292, 0xEA6BFB, 0x5FB11F, 0x8D5D08,
    0x560330, 0x46FC7B, 0x6BABF0, 0xCFBC20, 0x9AF436, 0x1DA9E3,
    0x91615E, 0xE61B08, 0x659985, 0x5F14A0, 0x68408D, 0xFFD880,
    0x4D7327, 0x310606, 0x1556CA, 0x73A8C9, 0x60E27B, 0xC08C6B,
};

const npio2_hw = [_]i32{
    0x3FF921FB, 0x400921FB, 0x4012D97C, 0x401921FB, 0x401F6A7A, 0x4022D97C,
    0x4025FDBB, 0x402921FB, 0x402C463A, 0x402F6A7A, 0x4031475C, 0x4032D97C,
    0x40346B9C, 0x4035FDBB, 0x40378FDB, 0x403921FB, 0x403AB41B, 0x403C463A,
    0x403DD85A, 0x403F6A7A, 0x40407E4C, 0x4041475C, 0x4042106C, 0x4042D97C,
    0x4043A28C, 0x40446B9C, 0x404534AC, 0x4045FDBB, 0x4046C6CB, 0x40478FDB,
    0x404858EB, 0x404921FB,
};

const two24 = 1.67772160000000000000e+07;
const twon24 = 5.96046447753906250000e-08;
const invpio2 = 6.36619772367581382433e-01;
const pio2_1 = 1.57079632673412561417e+00;
const pio2_1t = 6.07710050650619224932e-11;
const pio2_2 = 6.07710050630396597660e-11;
const pio2_2t = 2.02226624879595063154e-21;
const pio2_3 = 2.02226624871116645580e-21;
const pio2_3t = 8.47842766036889956997e-32;

fn remPio2(x: f64, y: *[2]f64) i32 {
    const hx = hi(x);
    const ix = hx & 0x7fffffff;
    if (ix <= 0x3fe921fb) {
        y[0] = x;
        y[1] = 0;
        return 0;
    }
    if (ix < 0x4002d97c) { // |x| < 3pi/4
        if (hx > 0) {
            var z = x - pio2_1;
            if (ix != 0x3ff921fb) {
                y[0] = z - pio2_1t;
                y[1] = (z - y[0]) - pio2_1t;
            } else {
                z -= pio2_2;
                y[0] = z - pio2_2t;
                y[1] = (z - y[0]) - pio2_2t;
            }
            return 1;
        } else {
            var z = x + pio2_1;
            if (ix != 0x3ff921fb) {
                y[0] = z + pio2_1t;
                y[1] = (z - y[0]) + pio2_1t;
            } else {
                z += pio2_2;
                y[0] = z + pio2_2t;
                y[1] = (z - y[0]) + pio2_2t;
            }
            return -1;
        }
    }
    if (ix <= 0x413921fb) { // |x| ~<= 2^19*(pi/2)
        var t = @abs(x);
        const n: i32 = @intFromFloat(t * invpio2 + 0.5);
        const fn_: f64 = @floatFromInt(n);
        var r = t - fn_ * pio2_1;
        var w = fn_ * pio2_1t;
        if (n < 32 and ix != npio2_hw[@intCast(n - 1)]) {
            y[0] = r - w;
        } else {
            const j = ix >> 20;
            y[0] = r - w;
            var i = j - ((hi(y[0]) >> 20) & 0x7ff);
            if (i > 16) {
                t = r;
                w = fn_ * pio2_2;
                r = t - w;
                w = fn_ * pio2_2t - ((t - r) - w);
                y[0] = r - w;
                i = j - ((hi(y[0]) >> 20) & 0x7ff);
                if (i > 49) {
                    t = r;
                    w = fn_ * pio2_3;
                    r = t - w;
                    w = fn_ * pio2_3t - ((t - r) - w);
                    y[0] = r - w;
                }
            }
        }
        y[1] = (r - y[0]) - w;
        if (hx < 0) {
            y[0] = -y[0];
            y[1] = -y[1];
            return -n;
        }
        return n;
    }
    if (ix >= 0x7ff00000) {
        y[0] = x - x;
        y[1] = y[0];
        return 0;
    }
    const e0 = (ix >> 20) - 1046;
    var z = fromWords(ix - (e0 << 20), lo(x));
    var tx: [3]f64 = undefined;
    for (0..2) |i| {
        tx[i] = @floatFromInt(@as(i32, @intFromFloat(z)));
        z = (z - tx[i]) * two24;
    }
    tx[2] = z;
    var nx: usize = 3;
    while (tx[nx - 1] == 0.0) nx -= 1;
    const n = kernelRemPio2(tx[0..nx], y, e0);
    if (hx < 0) {
        y[0] = -y[0];
        y[1] = -y[1];
        return -n;
    }
    return n;
}

const PIo2 = [_]f64{
    1.57079625129699707031e+00,
    7.54978941586159635335e-08,
    5.39030252995776476554e-15,
    3.28200341580791294123e-22,
    1.27065575308067607349e-29,
    1.22933308981111328932e-36,
    2.73370053816464559624e-44,
    2.16741683877804819444e-51,
};

fn kernelRemPio2(x: []const f64, y: *[2]f64, e0: i32) i32 {
    const jk: i32 = 4; // init_jk[2]
    const jp = jk;
    const jx: i32 = @as(i32, @intCast(x.len)) - 1;
    var jv: i32 = @divTrunc(e0 - 3, 24);
    if (jv < 0) jv = 0;
    var q0: i32 = e0 - 24 * (jv + 1);

    var f: [20]f64 = undefined;
    var q: [20]f64 = undefined;
    var fq: [20]f64 = undefined;
    var iq: [20]i32 = undefined;

    var j: i32 = jv - jx;
    const m = jx + jk;
    var i: i32 = 0;
    while (i <= m) : ({
        i += 1;
        j += 1;
    }) f[@intCast(i)] = if (j < 0) 0.0 else @floatFromInt(two_over_pi[@intCast(j)]);

    i = 0;
    while (i <= jk) : (i += 1) {
        var fw: f64 = 0.0;
        j = 0;
        while (j <= jx) : (j += 1) fw += x[@intCast(j)] * f[@intCast(jx + i - j)];
        q[@intCast(i)] = fw;
    }

    var jz: i32 = jk;
    var z: f64 = undefined;
    var n: i32 = undefined;
    var ih: i32 = undefined;
    while (true) { // recompute:
        i = 0;
        j = jz;
        z = q[@intCast(jz)];
        while (j > 0) : ({
            i += 1;
            j -= 1;
        }) {
            const fw: f64 = @floatFromInt(@as(i32, @intFromFloat(twon24 * z)));
            iq[@intCast(i)] = @intFromFloat(z - two24 * fw);
            z = q[@intCast(j - 1)] + fw;
        }

        z = scalbn(z, q0);
        z -= 8.0 * @floor(z * 0.125);
        n = @intFromFloat(z);
        z -= @floatFromInt(n);
        ih = 0;
        if (q0 > 0) {
            const k: u5 = @intCast(24 - q0);
            const t = iq[@intCast(jz - 1)] >> k;
            n += t;
            iq[@intCast(jz - 1)] -= t << k;
            ih = iq[@intCast(jz - 1)] >> @intCast(23 - q0);
        } else if (q0 == 0) {
            ih = iq[@intCast(jz - 1)] >> 23;
        } else if (z >= 0.5) {
            ih = 2;
        }

        if (ih > 0) {
            n += 1;
            var carry: i32 = 0;
            i = 0;
            while (i < jz) : (i += 1) {
                const v = iq[@intCast(i)];
                if (carry == 0) {
                    if (v != 0) {
                        carry = 1;
                        iq[@intCast(i)] = 0x1000000 - v;
                    }
                } else iq[@intCast(i)] = 0xffffff - v;
            }
            if (q0 > 0) {
                switch (q0) {
                    1 => iq[@intCast(jz - 1)] &= 0x7fffff,
                    2 => iq[@intCast(jz - 1)] &= 0x3fffff,
                    else => {},
                }
            }
            if (ih == 2) {
                z = 1.0 - z;
                if (carry != 0) z -= scalbn(1.0, q0);
            }
        }

        if (z == 0.0) {
            var acc: i32 = 0;
            i = jz - 1;
            while (i >= jk) : (i -= 1) acc |= iq[@intCast(i)];
            if (acc == 0) {
                var k: i32 = 1;
                while (iq[@intCast(jk - k)] == 0) k += 1;
                i = jz + 1;
                while (i <= jz + k) : (i += 1) {
                    f[@intCast(jx + i)] = @floatFromInt(two_over_pi[@intCast(jv + i)]);
                    var fw: f64 = 0.0;
                    j = 0;
                    while (j <= jx) : (j += 1) fw += x[@intCast(j)] * f[@intCast(jx + i - j)];
                    q[@intCast(i)] = fw;
                }
                jz += k;
                continue;
            }
        }
        break;
    }

    if (z == 0.0) {
        jz -= 1;
        q0 -= 24;
        while (iq[@intCast(jz)] == 0) {
            jz -= 1;
            q0 -= 24;
        }
    } else {
        z = scalbn(z, -q0);
        if (z >= two24) {
            const fw: f64 = @floatFromInt(@as(i32, @intFromFloat(twon24 * z)));
            iq[@intCast(jz)] = @intFromFloat(z - two24 * fw);
            jz += 1;
            q0 += 24;
            iq[@intCast(jz)] = @intFromFloat(fw);
        } else iq[@intCast(jz)] = @intFromFloat(z);
    }

    var fw = scalbn(1.0, q0);
    i = jz;
    while (i >= 0) : (i -= 1) {
        q[@intCast(i)] = fw * @as(f64, @floatFromInt(iq[@intCast(i)]));
        fw *= twon24;
    }

    i = jz;
    while (i >= 0) : (i -= 1) {
        fw = 0.0;
        var k: i32 = 0;
        while (k <= jp and k <= jz - i) : (k += 1) fw += PIo2[@intCast(k)] * q[@intCast(i + k)];
        fq[@intCast(jz - i)] = fw;
    }

    fw = 0.0;
    i = jz;
    while (i >= 0) : (i -= 1) fw += fq[@intCast(i)];
    y[0] = if (ih == 0) fw else -fw;
    fw = fq[0] - fw;
    i = 1;
    while (i <= jz) : (i += 1) fw += fq[@intCast(i)];
    y[1] = if (ih == 0) fw else -fw;
    return n & 7;
}

pub fn sin(x: f64) f64 {
    const ix = hi(x) & 0x7fffffff;
    if (ix <= 0x3fe921fb) return kernelSin(x, 0.0, 0);
    if (ix >= 0x7ff00000) return x - x;
    var y: [2]f64 = undefined;
    const n = remPio2(x, &y);
    return switch (n & 3) {
        0 => kernelSin(y[0], y[1], 1),
        1 => kernelCos(y[0], y[1]),
        2 => -kernelSin(y[0], y[1], 1),
        else => -kernelCos(y[0], y[1]),
    };
}

pub fn cos(x: f64) f64 {
    const ix = hi(x) & 0x7fffffff;
    if (ix <= 0x3fe921fb) return kernelCos(x, 0.0);
    if (ix >= 0x7ff00000) return x - x;
    var y: [2]f64 = undefined;
    const n = remPio2(x, &y);
    return switch (n & 3) {
        0 => kernelCos(y[0], y[1]),
        1 => -kernelSin(y[0], y[1], 1),
        2 => -kernelCos(y[0], y[1]),
        else => kernelSin(y[0], y[1], 1),
    };
}

const ln2_hi = 6.93147180369123816490e-01;
const ln2_lo = 1.90821492927058770002e-10;
const two54 = 1.80143985094819840000e+16;
const Lg1 = 6.666666666666735130e-01;
const Lg2 = 3.999999999940941908e-01;
const Lg3 = 2.857142874366239149e-01;
const Lg4 = 2.222219843214978396e-01;
const Lg5 = 1.818357216161805012e-01;
const Lg6 = 1.531383769920937332e-01;
const Lg7 = 1.479819860511658591e-01;

pub fn log(x_in: f64) f64 {
    var x = x_in;
    var hx = hi(x);
    const lx = lo(x);
    var k: i32 = 0;
    if (hx < 0x00100000) {
        if (((hx & 0x7fffffff) | @as(i32, @bitCast(lx))) == 0) return -std.math.inf(f64);
        if (hx < 0) return std.math.nan(f64);
        k -= 54;
        x *= two54;
        hx = hi(x);
    }
    if (hx >= 0x7ff00000) return x + x;
    k += (hx >> 20) - 1023;
    hx &= 0x000fffff;
    var i: i32 = (hx + 0x95f64) & 0x100000;
    x = withHi(x, hx | (i ^ 0x3ff00000));
    k += i >> 20;
    const f = x - 1.0;
    if ((0x000fffff & (2 + hx)) < 3) {
        if (f == 0.0) {
            if (k == 0) return 0.0;
            const dk: f64 = @floatFromInt(k);
            return dk * ln2_hi + dk * ln2_lo;
        }
        const R = f * f * (0.5 - 0.33333333333333333 * f);
        if (k == 0) return f - R;
        const dk: f64 = @floatFromInt(k);
        return dk * ln2_hi - ((R - dk * ln2_lo) - f);
    }
    const s = f / (2.0 + f);
    const dk: f64 = @floatFromInt(k);
    const z = s * s;
    i = hx - 0x6147a;
    const w = z * z;
    const j: i32 = 0x6b851 - hx;
    const t1 = w * (Lg2 + w * (Lg4 + w * Lg6));
    const t2 = z * (Lg1 + w * (Lg3 + w * (Lg5 + w * Lg7)));
    i |= j;
    const R = t2 + t1;
    if (i > 0) {
        const hfsq = 0.5 * f * f;
        if (k == 0) return f - (hfsq - s * (hfsq + R));
        return dk * ln2_hi - ((hfsq - (s * (hfsq + R) + dk * ln2_lo)) - f);
    }
    if (k == 0) return f - s * (f - R);
    return dk * ln2_hi - ((s * (f - R) - dk * ln2_lo) - f);
}

const bp = [_]f64{ 1.0, 1.5 };
const dp_h = [_]f64{ 0.0, 5.84962487220764160156e-01 };
const dp_l = [_]f64{ 0.0, 1.35003920212974897128e-08 };
const two53 = 9007199254740992.0;
const huge = 1.0e300;
const tiny = 1.0e-300;
const L1 = 5.99999999999994648725e-01;
const L2 = 4.28571428578550184252e-01;
const L3 = 3.33333329818377432918e-01;
const L4 = 2.72728123808534006489e-01;
const L5 = 2.30660745775561754067e-01;
const L6 = 2.06975017800338417784e-01;
const P1 = 1.66666666666666019037e-01;
const P2 = -2.77777777770155933842e-03;
const P3 = 6.61375632143793436117e-05;
const P4 = -1.65339022054652515390e-06;
const P5 = 4.13813679705723846039e-08;
const lg2 = 6.93147180559945286227e-01;
const lg2_h = 6.93147182464599609375e-01;
const lg2_l = -1.90465429995776804525e-09;
const ovt = 8.0085662595372944372e-17;
const cp = 9.61796693925975554329e-01;
const cp_h = 9.61796700954437255859e-01;
const cp_l = -7.02846165095275826516e-09;
const ivln2 = 1.44269504088896338700e+00;
const ivln2_h = 1.44269502162933349609e+00;
const ivln2_l = 1.92596299112661746887e-08;

pub fn pow(x: f64, y: f64) f64 {
    const hx = hi(x);
    const lx = lo(x);
    const hy = hi(y);
    const ly = lo(y);
    var ix = hx & 0x7fffffff;
    const iy = hy & 0x7fffffff;

    if ((iy | @as(i32, @bitCast(ly))) == 0) return 1.0;
    if (ix > 0x7ff00000 or (ix == 0x7ff00000 and lx != 0) or
        iy > 0x7ff00000 or (iy == 0x7ff00000 and ly != 0)) return x + y;

    var yisint: i32 = 0;
    if (hx < 0) {
        if (iy >= 0x43400000) {
            yisint = 2;
        } else if (iy >= 0x3ff00000) {
            const k = (iy >> 20) - 0x3ff;
            if (k > 20) {
                const sh: u5 = @intCast(52 - k);
                const j = ly >> sh;
                if ((j << sh) == ly) yisint = 2 - @as(i32, @intCast(j & 1));
            } else if (ly == 0) {
                const sh: u5 = @intCast(20 - k);
                const j = iy >> sh;
                if ((j << sh) == iy) yisint = 2 - (j & 1);
            }
        }
    }

    if (ly == 0) {
        if (iy == 0x7ff00000) {
            if (((ix - 0x3ff00000) | @as(i32, @bitCast(lx))) == 0) return y - y;
            if (ix >= 0x3ff00000) return if (hy >= 0) y else 0.0;
            return if (hy < 0) -y else 0.0;
        }
        if (iy == 0x3ff00000) return if (hy < 0) 1.0 / x else x;
        if (hy == 0x40000000) return x * x;
        if (hy == 0x3fe00000) {
            if (hx >= 0) return @sqrt(x);
        }
    }

    var ax = @abs(x);
    if (lx == 0) {
        if (ix == 0x7ff00000 or ix == 0 or ix == 0x3ff00000) {
            var z = ax;
            if (hy < 0) z = 1.0 / z;
            if (hx < 0) {
                if (((ix - 0x3ff00000) | yisint) == 0) {
                    z = (z - z) / (z - z);
                } else if (yisint == 1) z = -z;
            }
            return z;
        }
    }

    var n: i32 = (hx >> 31) + 1;
    if ((n | yisint) == 0) return (x - x) / (x - x);

    var s: f64 = 1.0;
    if ((n | (yisint - 1)) == 0) s = -1.0;

    var t1: f64 = undefined;
    var t2: f64 = undefined;
    if (iy > 0x41e00000) { // |y| > 2**31
        if (iy > 0x43f00000) {
            if (ix <= 0x3fefffff) return if (hy < 0) huge * huge else tiny * tiny;
            if (ix >= 0x3ff00000) return if (hy > 0) huge * huge else tiny * tiny;
        }
        if (ix < 0x3fefffff) return if (hy < 0) s * huge * huge else s * tiny * tiny;
        if (ix > 0x3ff00000) return if (hy > 0) s * huge * huge else s * tiny * tiny;
        const t = ax - 1.0;
        const w = (t * t) * (0.5 - t * (0.3333333333333333333333 - t * 0.25));
        const u = ivln2_h * t;
        const v = t * ivln2_l - w * ivln2;
        t1 = withLo(u + v, 0);
        t2 = v - (t1 - u);
    } else {
        n = 0;
        if (ix < 0x00100000) {
            ax *= two53;
            n -= 53;
            ix = hi(ax);
        }
        n += (ix >> 20) - 0x3ff;
        const j = ix & 0x000fffff;
        ix = j | 0x3ff00000;
        var k: usize = undefined;
        if (j <= 0x3988E) {
            k = 0;
        } else if (j < 0xBB67A) {
            k = 1;
        } else {
            k = 0;
            n += 1;
            ix -= 0x00100000;
        }
        ax = withHi(ax, ix);

        var u = ax - bp[k];
        var v = 1.0 / (ax + bp[k]);
        const ss = u * v;
        const s_h = withLo(ss, 0);
        var t_h = fromWords(((ix >> 1) | 0x20000000) + 0x00080000 + (@as(i32, @intCast(k)) << 18), 0);
        var t_l = ax - (t_h - bp[k]);
        const s_l = v * ((u - s_h * t_h) - s_h * t_l);
        var s2 = ss * ss;
        var r = s2 * s2 * (L1 + s2 * (L2 + s2 * (L3 + s2 * (L4 + s2 * (L5 + s2 * L6)))));
        r += s_l * (s_h + ss);
        s2 = s_h * s_h;
        t_h = withLo(3.0 + s2 + r, 0);
        t_l = r - ((t_h - 3.0) - s2);
        u = s_h * t_h;
        v = s_l * t_h + t_l * ss;
        const p_h = withLo(u + v, 0);
        const p_l = v - (p_h - u);
        const z_h = cp_h * p_h;
        const z_l = cp_l * p_h + p_l * cp + dp_l[k];
        const t: f64 = @floatFromInt(n);
        t1 = withLo(((z_h + z_l) + dp_h[k]) + t, 0);
        t2 = z_l - (((t1 - t) - dp_h[k]) - z_h);
    }

    const y1 = withLo(y, 0);
    const p_l = (y - y1) * t1 + y * t2;
    var p_h = y1 * t1;
    var z = p_l + p_h;
    var j = hi(z);
    var i: i32 = @bitCast(lo(z));
    if (j >= 0x40900000) {
        if (((j - 0x40900000) | i) != 0) return s * huge * huge;
        if (p_l + ovt > z - p_h) return s * huge * huge;
    } else if ((j & 0x7fffffff) >= 0x4090cc00) {
        if (((j -% @as(i32, @bitCast(@as(u32, 0xc090cc00)))) | i) != 0) return s * tiny * tiny;
        if (p_l <= z - p_h) return s * tiny * tiny;
    }

    i = j & 0x7fffffff;
    var k = (i >> 20) - 0x3ff;
    n = 0;
    if (i > 0x3fe00000) {
        n = j + (@as(i32, 0x00100000) >> @intCast(k + 1));
        k = ((n & 0x7fffffff) >> 20) - 0x3ff;
        const t = fromWords(n & ~(@as(i32, 0x000fffff) >> @intCast(k)), 0);
        n = ((n & 0x000fffff) | 0x00100000) >> @intCast(20 - k);
        if (j < 0) n = -n;
        p_h -= t;
    }
    const t = withLo(p_l + p_h, 0);
    const u = t * lg2_h;
    const v = (p_l - (t - p_h)) * lg2 + t * lg2_l;
    z = u + v;
    const w = v - (z - u);
    const tt = z * z;
    const tt1 = z - tt * (P1 + tt * (P2 + tt * (P3 + tt * (P4 + tt * P5))));
    const r = (z * tt1) / (tt1 - 2.0) - (w + z * w);
    z = 1.0 - (r - z);
    j = hi(z);
    j +%= n << 20;
    if ((j >> 20) <= 0) {
        z = scalbn(z, n);
    } else {
        z = withHi(z, hi(z) +% (n << 20));
    }
    return s * z;
}

pub fn atan(x: f64) f64 {
    return std.math.atan(x);
}

pub fn atan2(y: f64, x: f64) f64 {
    return std.math.atan2(y, x);
}

pub fn sqrt(x: f64) f64 {
    return @sqrt(x);
}
