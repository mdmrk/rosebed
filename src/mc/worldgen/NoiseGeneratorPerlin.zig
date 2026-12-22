const java = @import("java");

const NoiseGeneratorPerlin = @This();

permutations: [512]i32,
x_coord: f64,
y_coord: f64,
z_coord: f64,

/// java: NoiseGeneratorPerlin.<init>(Ljava/util/Random;)V
pub fn init(rand: *java.Random) NoiseGeneratorPerlin {
    var self: NoiseGeneratorPerlin = undefined;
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

fn permutation(self: *const NoiseGeneratorPerlin, i: i32) i32 {
    return self.permutations[@intCast(i)];
}

// One axis: the lattice cell (kept to 0..255), the place inside it and the fade curve of that.
const Axis = struct { cell: i32, at: f64, fade: f64 };

fn axis(value: f64) Axis {
    var floor = java.int.d2i(value);
    if (value < @as(f64, @floatFromInt(floor))) floor -%= 1;
    const at = value - @as(f64, @floatFromInt(floor));
    return .{ .cell = floor & 255, .at = at, .fade = at * at * at * (at * (at * 6.0 - 15.0) + 10.0) };
}

/// java: NoiseGeneratorPerlin.generateNoise(DDD)D
pub fn generateNoise(self: *const NoiseGeneratorPerlin, x: f64, y: f64, z: f64) f64 {
    const ax = axis(x + self.x_coord);
    const ay = axis(y + self.y_coord);
    const az = axis(z + self.z_coord);
    const a = self.permutation(ax.cell) + ay.cell;
    const aa = self.permutation(a) + az.cell;
    const ab = self.permutation(a + 1) + az.cell;
    const b = self.permutation(ax.cell + 1) + ay.cell;
    const ba = self.permutation(b) + az.cell;
    const bb = self.permutation(b + 1) + az.cell;
    return lerp(
        az.fade,
        lerp(
            ay.fade,
            lerp(ax.fade, grad(self.permutation(aa), ax.at, ay.at, az.at), grad(self.permutation(ba), ax.at - 1.0, ay.at, az.at)),
            lerp(ax.fade, grad(self.permutation(ab), ax.at, ay.at - 1.0, az.at), grad(self.permutation(bb), ax.at - 1.0, ay.at - 1.0, az.at)),
        ),
        lerp(
            ay.fade,
            lerp(ax.fade, grad(self.permutation(aa + 1), ax.at, ay.at, az.at - 1.0), grad(self.permutation(ba + 1), ax.at - 1.0, ay.at, az.at - 1.0)),
            lerp(ax.fade, grad(self.permutation(ab + 1), ax.at, ay.at - 1.0, az.at - 1.0), grad(self.permutation(bb + 1), ax.at - 1.0, ay.at - 1.0, az.at - 1.0)),
        ),
    );
}

/// java: NoiseGeneratorPerlin.lerp(DDD)D
pub fn lerp(t: f64, a: f64, b: f64) f64 {
    return a + t * (b - a);
}

/// java: NoiseGeneratorPerlin.func_4110_a(IDD)D
pub fn grad2D(hash: i32, x: f64, z: f64) f64 {
    const h = hash & 15;
    const u = @as(f64, @floatFromInt(1 - ((h & 8) >> 3))) * x;
    const v = if (h < 4) 0.0 else if (h != 12 and h != 14) z else x;
    return (if (h & 1 == 0) u else -u) + (if (h & 2 == 0) v else -v);
}

/// java: NoiseGeneratorPerlin.grad(IDDD)D
pub fn grad(hash: i32, x: f64, y: f64, z: f64) f64 {
    const h = hash & 15;
    const u = if (h < 8) x else y;
    const v = if (h < 4) y else if (h != 12 and h != 14) z else x;
    return (if (h & 1 == 0) u else -u) + (if (h & 2 == 0) v else -v);
}

/// java: NoiseGeneratorPerlin.func_801_a(DD)D
pub fn noise2D(self: *const NoiseGeneratorPerlin, x: f64, z: f64) f64 {
    return self.generateNoise(x, z, 0.0);
}

/// java: NoiseGeneratorPerlin.func_805_a([DDDDIIIDDDD)V
pub fn populateNoiseArray(self: *const NoiseGeneratorPerlin, out: []f64, x: f64, y: f64, z: f64, x_size: i32, y_size: i32, z_size: i32, x_scale: f64, y_scale: f64, z_scale: f64, amplitude: f64) void {
    const strength = 1.0 / amplitude;
    var n: usize = 0;
    if (y_size == 1) {
        for (0..@intCast(x_size)) |i| {
            const ax = axis((x + @as(f64, @floatFromInt(i))) * x_scale + self.x_coord);
            for (0..@intCast(z_size)) |k| {
                const az = axis((z + @as(f64, @floatFromInt(k))) * z_scale + self.z_coord);
                const a = self.permutation(self.permutation(ax.cell)) + az.cell;
                const b = self.permutation(self.permutation(ax.cell + 1)) + az.cell;
                const near = lerp(ax.fade, grad2D(self.permutation(a), ax.at, az.at), grad(self.permutation(b), ax.at - 1.0, 0.0, az.at));
                const far = lerp(ax.fade, grad(self.permutation(a + 1), ax.at, 0.0, az.at - 1.0), grad(self.permutation(b + 1), ax.at - 1.0, 0.0, az.at - 1.0));
                out[n] += lerp(az.fade, near, far) * strength;
                n += 1;
            }
        }
        return;
    }

    // Kept while y stays in the same cell, as in Java: they are not recomputed for its new `at`.
    var last_y: i32 = -1;
    var near_low: f64 = 0.0;
    var near_high: f64 = 0.0;
    var far_low: f64 = 0.0;
    var far_high: f64 = 0.0;
    for (0..@intCast(x_size)) |i| {
        const ax = axis((x + @as(f64, @floatFromInt(i))) * x_scale + self.x_coord);
        for (0..@intCast(z_size)) |k| {
            const az = axis((z + @as(f64, @floatFromInt(k))) * z_scale + self.z_coord);
            for (0..@intCast(y_size)) |j| {
                const ay = axis((y + @as(f64, @floatFromInt(j))) * y_scale + self.y_coord);
                if (j == 0 or ay.cell != last_y) {
                    last_y = ay.cell;
                    const a = self.permutation(ax.cell) + ay.cell;
                    const aa = self.permutation(a) + az.cell;
                    const ab = self.permutation(a + 1) + az.cell;
                    const b = self.permutation(ax.cell + 1) + ay.cell;
                    const ba = self.permutation(b) + az.cell;
                    const bb = self.permutation(b + 1) + az.cell;
                    near_low = lerp(ax.fade, grad(self.permutation(aa), ax.at, ay.at, az.at), grad(self.permutation(ba), ax.at - 1.0, ay.at, az.at));
                    near_high = lerp(ax.fade, grad(self.permutation(ab), ax.at, ay.at - 1.0, az.at), grad(self.permutation(bb), ax.at - 1.0, ay.at - 1.0, az.at));
                    far_low = lerp(ax.fade, grad(self.permutation(aa + 1), ax.at, ay.at, az.at - 1.0), grad(self.permutation(ba + 1), ax.at - 1.0, ay.at, az.at - 1.0));
                    far_high = lerp(ax.fade, grad(self.permutation(ab + 1), ax.at, ay.at - 1.0, az.at - 1.0), grad(self.permutation(bb + 1), ax.at - 1.0, ay.at - 1.0, az.at - 1.0));
                }
                out[n] += lerp(az.fade, lerp(ay.fade, near_low, near_high), lerp(ay.fade, far_low, far_high)) * strength;
                n += 1;
            }
        }
    }
}
