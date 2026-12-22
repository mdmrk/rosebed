const java = @import("java");

const NoiseGenerator2 = @import("NoiseGenerator2.zig");

const NoiseGeneratorOctaves2 = @This();

generators: [16]NoiseGenerator2,
count: usize,

/// java: NoiseGeneratorOctaves2.<init>(Ljava/util/Random;I)V
pub fn init(rand: *java.Random, count: i32) NoiseGeneratorOctaves2 {
    var self: NoiseGeneratorOctaves2 = undefined;
    self.count = @intCast(count);
    for (self.generators[0..self.count]) |*g| g.* = NoiseGenerator2.init(rand);
    return self;
}

/// java: NoiseGeneratorOctaves2.func_4111_a([DDDIIDDDD)[D
pub fn generateNoiseGain(self: *const NoiseGeneratorOctaves2, out: []f64, x: f64, z: f64, x_size: i32, z_size: i32, x_scale: f64, z_scale: f64, lacunarity: f64, gain: f64) void {
    const var8: f64 = x_scale / 1.5;
    const var10: f64 = z_scale / 1.5;
    if (out.len >= @as(usize, @intCast(x_size)) * @as(usize, @intCast(z_size))) {
        @memset(out, 0.0);
    }
    var var21: f64 = 1.0;
    var var18: f64 = 1.0;
    for (self.generators[0..self.count]) |*g| {
        g.populateNoiseArray(out, x, z, x_size, z_size, var8 * var18, var10 * var18, 0.55 / var21);
        var18 *= lacunarity;
        var21 *= gain;
    }
}

/// java: NoiseGeneratorOctaves2.func_4112_a([DDDIIDDD)[D
pub fn generateNoise(self: *const NoiseGeneratorOctaves2, out: []f64, x: f64, z: f64, x_size: i32, z_size: i32, x_scale: f64, z_scale: f64, lacunarity: f64) void {
    self.generateNoiseGain(out, x, z, x_size, z_size, x_scale, z_scale, lacunarity, 0.5);
}
