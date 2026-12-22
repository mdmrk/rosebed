const std = @import("std");

const java = @import("java");
const oop = java.oop;

const ChunkCoordIntPair = @import("../util/ChunkCoordIntPair.zig");
const WorldChunkManager = @import("WorldChunkManager.zig");

const WorldChunkManagerHell = @This();

const BiomeGenBase = WorldChunkManager.BiomeGenBase;

pub const Base = WorldChunkManager;

base: WorldChunkManager,
biome: *BiomeGenBase,
fixed_temperature: f64,
fixed_humidity: f64,

/// java: WorldChunkManagerHell.<init>(LBiomeGenBase;DD)V
pub fn init(gpa: std.mem.Allocator, biome: *BiomeGenBase, temperature: f64, humidity: f64) WorldChunkManagerHell {
    return .{
        .base = .initEmpty(gpa, .hell),
        .biome = biome,
        .fixed_temperature = temperature,
        .fixed_humidity = humidity,
    };
}

/// java: WorldChunkManagerHell.getBiomeGenAtChunkCoord(LChunkCoordIntPair;)LBiomeGenBase;
pub fn getBiomeGenAtChunkCoord(self: *WorldChunkManagerHell, _: ChunkCoordIntPair) *BiomeGenBase {
    return self.biome;
}

/// java: WorldChunkManagerHell.getBiomeGenAt(II)LBiomeGenBase;
pub fn getBiomeGenAt(self: *WorldChunkManagerHell, _: i32, _: i32) *BiomeGenBase {
    return self.biome;
}

/// java: WorldChunkManagerHell.getTemperature(II)D
pub fn getTemperature(self: *WorldChunkManagerHell, _: i32, _: i32) f64 {
    return self.fixed_temperature;
}

/// java: WorldChunkManagerHell.func_4069_a(IIII)[LBiomeGenBase;
pub fn getBiomes(self: *WorldChunkManagerHell, x: i32, z: i32, x_size: i32, z_size: i32) []*BiomeGenBase {
    const manager = &self.base;
    manager.biomes = oop.virtual(WorldChunkManager, "loadBlockGeneratorData", manager, .{ @as(?[]*BiomeGenBase, manager.biomes), x, z, x_size, z_size });
    return manager.biomes;
}

/// java: WorldChunkManagerHell.getTemperatures([DIIII)[D
pub fn getTemperatures(self: *WorldChunkManagerHell, array: ?[]f64, _: i32, _: i32, x_size: i32, z_size: i32) []f64 {
    var out: []f64 = array orelse &.{};
    if (array == null or out.len < x_size *% z_size) {
        out = self.base.newArray(f64, out, x_size *% z_size);
    }

    @memset(out[0..@intCast(x_size *% z_size)], self.fixed_temperature);
    return out;
}

/// java: WorldChunkManagerHell.loadBlockGeneratorData([LBiomeGenBase;IIII)[LBiomeGenBase;
pub fn loadBlockGeneratorData(self: *WorldChunkManagerHell, array: ?[]*BiomeGenBase, _: i32, _: i32, x_size: i32, z_size: i32) []*BiomeGenBase {
    const manager = &self.base;
    var out: []*BiomeGenBase = array orelse &.{};
    if (array == null or out.len < x_size *% z_size) {
        out = manager.newArray(*BiomeGenBase, out, x_size *% z_size);
    }

    if (manager.temperature.len == 0 or manager.temperature.len < x_size *% z_size) {
        manager.temperature = manager.newArray(f64, manager.temperature, x_size *% z_size);
        manager.humidity = manager.newArray(f64, manager.humidity, x_size *% z_size);
    }

    const len: usize = @intCast(x_size *% z_size);
    @memset(out[0..len], self.biome);
    @memset(manager.humidity[0..len], self.fixed_humidity);
    @memset(manager.temperature[0..len], self.fixed_temperature);
    return out;
}
