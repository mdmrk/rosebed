const std = @import("std");
const java = @import("java");

const NoiseGenerator2 = @This();

// In f64 as in Java: a bare 3.0 is a comptime_float, which rounds later and gives other bits.
/// java: NoiseGenerator2.<clinit>()V
const grad_table = [12][3]i32{
    .{ 1, 1, 0 }, .{ -1, 1, 0 }, .{ 1, -1, 0 }, .{ -1, -1, 0 },
    .{ 1, 0, 1 }, .{ -1, 0, 1 }, .{ 1, 0, -1 }, .{ -1, 0, -1 },
    .{ 0, 1, 1 }, .{ 0, -1, 1 }, .{ 0, 1, -1 }, .{ 0, -1, -1 },
};

/// java: NoiseGenerator2.<clinit>()V
const skew: f64 = 0.5 * (@sqrt(@as(f64, 3.0)) - 1.0);
/// java: NoiseGenerator2.<clinit>()V
const unscale: f64 = (3.0 - @sqrt(@as(f64, 3.0))) / 6.0;

permutations: [512]i32,
x_coord: f64,
y_coord: f64,
z_coord: f64,

/// java: NoiseGenerator2.<init>(Ljava/util/Random;)V
pub fn init(rand: *java.Random) NoiseGenerator2 {
    var self: NoiseGenerator2 = undefined;
    self.x_coord = rand.nextDouble() * 256.0;
    self.y_coord = rand.nextDouble() * 256.0;
    self.z_coord = rand.nextDouble() * 256.0;

    for (self.permutations[0..256], 0..) |*p, i| p.* = @intCast(i);
    for (0..256) |i| {
        const n: i32 = @intCast(i);
        const other: usize = @intCast(rand.nextIntBound(256 - n) + n);
        const old = self.permutations[i];
        self.permutations[i] = self.permutations[other];
        self.permutations[other] = old;
        self.permutations[i + 256] = self.permutations[i];
    }

    return self;
}

/// java: NoiseGenerator2.wrap(D)I
fn wrap(value: f64) i32 {
    return if (value > 0.0) java.int.d2i(value) else java.int.d2i(value) -% 1;
}

/// java: NoiseGenerator2.func_4156_a([IDD)D
fn grad(table: [3]i32, x: f64, z: f64) f64 {
    return @as(f64, @floatFromInt(table[0])) * x + @as(f64, @floatFromInt(table[1])) * z;
}

// One lattice corner: its gradient index, the place inside it and the falloff of that.
const Corner = struct { gi: usize, at: f64, other: f64 };

fn corner(gi: usize, at: f64, other: f64) Corner {
    return .{ .gi = gi, .at = at, .other = other };
}

/// java: NoiseGenerator2.func_4157_a([DDDIIDDD)V
pub fn populateNoiseArray(self: *const NoiseGenerator2, out: []f64, x: f64, z: f64, x_size: i32, z_size: i32, x_scale: f64, z_scale: f64, amplitude: f64) void {
    var n: usize = 0;
    for (0..@intCast(x_size)) |i| {
        const xw = (x + @as(f64, @floatFromInt(i))) * x_scale + self.x_coord;

        for (0..@intCast(z_size)) |j| {
            const zw = (z + @as(f64, @floatFromInt(j))) * z_scale + self.y_coord;
            const shear = (xw + zw) * skew;
            const ii0 = wrap(xw + shear);
            const jj0 = wrap(zw + shear);
            const unskew = @as(f64, @floatFromInt(ii0 +% jj0)) * unscale;
            const x0 = @as(f64, @floatFromInt(ii0)) - unskew;
            const z0 = @as(f64, @floatFromInt(jj0)) - unskew;
            const x1 = xw - x0;
            const z1 = zw - z0;

            const di: i32 = if (x1 > z1) 1 else 0;
            const dj: i32 = if (x1 > z1) 0 else 1;

            const ii: usize = @intCast(ii0 & 255);
            const jj: usize = @intCast(jj0 & 255);
            const p0: usize = @intCast(self.permutations[jj]);

            const c0 = corner(
                @intCast(@rem(self.permutations[ii + p0], 12)),
                x1,
                z1,
            );
            const c1 = corner(
                @intCast(@rem(self.permutations[ii + @as(usize, @intCast(di)) + @as(usize, @intCast(self.permutations[jj + @as(usize, @intCast(dj))]))], 12)),
                x1 - @as(f64, @floatFromInt(di)) + unscale,
                z1 - @as(f64, @floatFromInt(dj)) + unscale,
            );
            const c2 = corner(
                @intCast(@rem(self.permutations[ii + 1 + @as(usize, @intCast(self.permutations[jj + 1]))], 12)),
                x1 - 1.0 + 2.0 * unscale,
                z1 - 1.0 + 2.0 * unscale,
            );

            out[n] += 70.0 * (falloff(c0) + falloff(c1) + falloff(c2)) * amplitude;
            n += 1;
        }
    }
}

// var56/var58/var60 of Java: 0.5 - x*x - z*z, squared twice when it stays positive.
fn falloff(c: Corner) f64 {
    var t = 0.5 - c.at * c.at - c.other * c.other;
    if (t < 0.0) return 0.0;
    t *= t;
    return t * t * grad(grad_table[c.gi], c.at, c.other);
}
