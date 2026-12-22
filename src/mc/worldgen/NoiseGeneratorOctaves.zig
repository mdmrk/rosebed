const java = @import("java");

const NoiseGeneratorPerlin = @import("NoiseGeneratorPerlin.zig");

const NoiseGeneratorOctaves = @This();

generators: [16]NoiseGeneratorPerlin, // the game never asks for more
count: usize,

/// java: NoiseGeneratorOctaves.<init>(Ljava/util/Random;I)V
pub fn init(rand: *java.Random, count: i32) NoiseGeneratorOctaves {
    var self: NoiseGeneratorOctaves = undefined;
    self.count = @intCast(count);
    for (self.generators[0..self.count]) |*g| g.* = .init(rand);
    return self;
}

/// java: NoiseGeneratorOctaves.func_806_a(DD)D
pub fn noise2D(self: *const NoiseGeneratorOctaves, x: f64, z: f64) f64 {
    var sum: f64 = 0.0;
    var amplitude: f64 = 1.0;
    for (self.generators[0..self.count]) |*g| {
        sum += g.noise2D(x * amplitude, z * amplitude) / amplitude;
        amplitude /= 2.0;
    }
    return sum;
}

/// java: NoiseGeneratorOctaves.generateNoiseOctaves([DDDDIIIDDD)[D
pub fn generateNoiseOctaves(self: *const NoiseGeneratorOctaves, out: []f64, x: f64, y: f64, z: f64, x_size: i32, y_size: i32, z_size: i32, x_scale: f64, y_scale: f64, z_scale: f64) void {
    @memset(out, 0.0);
    var amplitude: f64 = 1.0;
    for (self.generators[0..self.count]) |*g| {
        g.populateNoiseArray(out, x, y, z, x_size, y_size, z_size, x_scale * amplitude, y_scale * amplitude, z_scale * amplitude, amplitude);
        amplitude /= 2.0;
    }
}

/// java: NoiseGeneratorOctaves.func_4109_a([DIIIIDDD)[D
pub fn generateNoiseOctaves2D(self: *const NoiseGeneratorOctaves, out: []f64, x: i32, z: i32, x_size: i32, z_size: i32, x_scale: f64, z_scale: f64, _: f64) void {
    self.generateNoiseOctaves(out, @floatFromInt(x), 10.0, @floatFromInt(z), x_size, 1, z_size, x_scale, 1.0, z_scale);
}
