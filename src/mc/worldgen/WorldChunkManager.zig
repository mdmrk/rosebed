const std = @import("std");

const java = @import("java");
const oop = java.oop;

const ChunkCoordIntPair = @import("../util/ChunkCoordIntPair.zig");
const World = @import("../world/World.zig");
const NoiseGeneratorOctaves2 = @import("NoiseGeneratorOctaves2.zig");
const WorldChunkManagerHell = @import("WorldChunkManagerHell.zig");

const WorldChunkManager = @This();

// TODO(port: biomes) only the identity of a biome and the lookup by climate.
pub const BiomeGenBase = enum {
    rainforest,
    swampland,
    seasonal_forest,
    forest,
    savanna,
    shrubland,
    taiga,
    desert,
    plains,
    ice_desert,
    tundra,
    hell,
    sky,

    pub fn getBiomeFromLookup(temperature: f64, humidity: f64) BiomeGenBase {
        const i = java.int.d2i(temperature * 63.0);
        const j = java.int.d2i(humidity * 63.0);
        const index: usize = @intCast(i +% j *% 64);
        std.debug.assert(index < 4096);
        return getBiome(@as(f32, @floatFromInt(index % 64)) / 63.0, @as(f32, @floatFromInt(index / 64)) / 63.0);
    }

    fn getBiome(t: f32, h_in: f32) BiomeGenBase {
        const h = h_in * t;
        return if (t < 0.1) .tundra else if (h < 0.2) (if (t < 0.5) .tundra else if (t < 0.95) .savanna else .desert) else if (h > 0.5 and t < 0.7) .swampland else if (t < 0.5) .taiga else if (t < 0.97) (if (h < 0.35) .shrubland else .forest) else if (h < 0.45) .plains else if (h < 0.9) .seasonal_forest else .rainforest;
    }
};

pub const Kind = enum {
    plain,
    hell,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => WorldChunkManager,
            .hell => WorldChunkManagerHell,
        };
    }
};

kind: Kind,
// Owns the arrays below and the ones the array methods hand out.
gpa: std.mem.Allocator,
// Not set in a WorldChunkManagerHell, which overrides every method that reads them.
temperature_noise: NoiseGeneratorOctaves2 = undefined,
humidity_noise: NoiseGeneratorOctaves2 = undefined,
detail_noise: NoiseGeneratorOctaves2 = undefined,
temperature: []f64 = &.{},
humidity: []f64 = &.{},
detail: []f64 = &.{},
biomes: []BiomeGenBase = &.{},

/// java: WorldChunkManager.<init>()V
pub fn initEmpty(gpa: std.mem.Allocator, kind: Kind) WorldChunkManager {
    return .{ .kind = kind, .gpa = gpa };
}

/// java: WorldChunkManager.<init>(LWorld;)V
pub fn init(self: *WorldChunkManager, gpa: std.mem.Allocator, world: *const World) void {
    self.* = initEmpty(gpa, .plain);
    var temperature_rand: java.Random = .init(world.getRandomSeed() *% 9871);
    self.temperature_noise = .init(&temperature_rand, 4);
    var humidity_rand: java.Random = .init(world.getRandomSeed() *% 39811);
    self.humidity_noise = .init(&humidity_rand, 4);
    var detail_rand: java.Random = .init(world.getRandomSeed() *% 543321);
    self.detail_noise = .init(&detail_rand, 2);
}

pub fn deinit(self: *WorldChunkManager) void {
    self.gpa.free(self.temperature);
    self.gpa.free(self.humidity);
    self.gpa.free(self.detail);
    self.gpa.free(self.biomes);
}

// A new array where Java makes one; the old one, which Java leaves to the collector, is freed.
pub fn newArray(self: *WorldChunkManager, comptime T: type, old: []T, len: i32) []T {
    const array = self.gpa.alloc(T, @intCast(len)) catch @panic("out of memory");
    self.gpa.free(old);
    return array;
}

// The allocating half of NoiseGeneratorOctaves2.func_4112_a.
fn generate(self: *WorldChunkManager, noise: *const NoiseGeneratorOctaves2, array: []f64, x: i32, z: i32, x_size: i32, z_size: i32, x_scale: f64, z_scale: f64, lacunarity: f64) []f64 {
    const len = x_size *% z_size;
    const out = if (array.len < len) self.newArray(f64, array, len) else array;
    noise.generateNoise(out, @floatFromInt(x), @floatFromInt(z), x_size, z_size, x_scale, z_scale, lacunarity);
    return out;
}

/// java: WorldChunkManager.getBiomeGenAtChunkCoord(LChunkCoordIntPair;)LBiomeGenBase;
pub fn getBiomeGenAtChunkCoord(self: *WorldChunkManager, chunk: ChunkCoordIntPair) BiomeGenBase {
    return oop.virtual(WorldChunkManager, "getBiomeGenAt", self, .{ java.int.ishl(chunk.chunk_x_pos, 4), java.int.ishl(chunk.chunk_z_pos, 4) });
}

/// java: WorldChunkManager.getBiomeGenAt(II)LBiomeGenBase;
pub fn getBiomeGenAt(self: *WorldChunkManager, x: i32, z: i32) BiomeGenBase {
    return oop.virtual(WorldChunkManager, "getBiomes", self, .{ x, z, 1, 1 })[0];
}

/// java: WorldChunkManager.getTemperature(II)D
pub fn getTemperature(self: *WorldChunkManager, x: i32, z: i32) f64 {
    const scale: f64 = @as(f32, 0.025);
    self.temperature = self.generate(&self.temperature_noise, self.temperature, x, z, 1, 1, scale, scale, 0.5);
    return self.temperature[0];
}

/// java: WorldChunkManager.func_4069_a(IIII)[LBiomeGenBase;
pub fn getBiomes(self: *WorldChunkManager, x: i32, z: i32, x_size: i32, z_size: i32) []BiomeGenBase {
    self.biomes = oop.virtual(WorldChunkManager, "loadBlockGeneratorData", self, .{ @as(?[]BiomeGenBase, self.biomes), x, z, x_size, z_size });
    return self.biomes;
}

/// java: WorldChunkManager.getTemperatures([DIIII)[D
pub fn getTemperatures(self: *WorldChunkManager, array: ?[]f64, x: i32, z: i32, x_size: i32, z_size: i32) []f64 {
    var out: []f64 = array orelse &.{};
    if (array == null or out.len < x_size *% z_size) {
        out = self.newArray(f64, out, x_size *% z_size);
    }

    const scale: f64 = @as(f32, 0.025);
    out = self.generate(&self.temperature_noise, out, x, z, x_size, z_size, scale, scale, 0.25);
    self.detail = self.generate(&self.detail_noise, self.detail, x, z, x_size, z_size, 0.25, 0.25, 0.5882352941176471);
    var n: usize = 0;

    var i: i32 = 0;
    while (i < x_size) : (i += 1) {
        var j: i32 = 0;
        while (j < z_size) : (j += 1) {
            const detail = self.detail[n] * 1.1 + 0.5;
            const weight: f64 = 0.01;
            const rest: f64 = 1.0 - weight;
            var temperature = (out[n] * 0.15 + 0.7) * rest + detail * weight;
            temperature = 1.0 - (1.0 - temperature) * (1.0 - temperature);
            if (temperature < 0.0) {
                temperature = 0.0;
            }

            if (temperature > 1.0) {
                temperature = 1.0;
            }

            out[n] = temperature;
            n += 1;
        }
    }

    return out;
}

/// java: WorldChunkManager.loadBlockGeneratorData([LBiomeGenBase;IIII)[LBiomeGenBase;
pub fn loadBlockGeneratorData(self: *WorldChunkManager, array: ?[]BiomeGenBase, x: i32, z: i32, x_size: i32, z_size: i32) []BiomeGenBase {
    var out: []BiomeGenBase = array orelse &.{};
    if (array == null or out.len < x_size *% z_size) {
        out = self.newArray(BiomeGenBase, out, x_size *% z_size);
    }

    // x_size twice, as in b1.7.3.
    const temperature_scale: f64 = @as(f32, 0.025);
    const humidity_scale: f64 = @as(f32, 0.05);
    self.temperature = self.generate(&self.temperature_noise, self.temperature, x, z, x_size, x_size, temperature_scale, temperature_scale, 0.25);
    self.humidity = self.generate(&self.humidity_noise, self.humidity, x, z, x_size, x_size, humidity_scale, humidity_scale, 1.0 / @as(f64, 3.0));
    self.detail = self.generate(&self.detail_noise, self.detail, x, z, x_size, x_size, 0.25, 0.25, 0.5882352941176471);
    var n: usize = 0;

    var i: i32 = 0;
    while (i < x_size) : (i += 1) {
        var j: i32 = 0;
        while (j < z_size) : (j += 1) {
            const detail = self.detail[n] * 1.1 + 0.5;
            var weight: f64 = 0.01;
            var rest: f64 = 1.0 - weight;
            var temperature = (self.temperature[n] * 0.15 + 0.7) * rest + detail * weight;
            weight = 0.002;
            rest = 1.0 - weight;
            var humidity = (self.humidity[n] * 0.15 + 0.5) * rest + detail * weight;
            temperature = 1.0 - (1.0 - temperature) * (1.0 - temperature);
            if (temperature < 0.0) {
                temperature = 0.0;
            }

            if (humidity < 0.0) {
                humidity = 0.0;
            }

            if (temperature > 1.0) {
                temperature = 1.0;
            }

            if (humidity > 1.0) {
                humidity = 1.0;
            }

            self.temperature[n] = temperature;
            self.humidity[n] = humidity;
            out[n] = BiomeGenBase.getBiomeFromLookup(temperature, humidity);
            n += 1;
        }
    }

    return out;
}
