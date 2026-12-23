const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Material = @import("../block/Material.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Vec3D = @import("../util/Vec3D.zig");
const BiomeGenBase = @import("../worldgen/BiomeGenBase.zig");
const ChunkProviderSky = @import("../worldgen/ChunkProviderSky.zig");
const WorldChunkManagerHell = @import("../worldgen/WorldChunkManagerHell.zig");
const IChunkProvider = @import("IChunkProvider.zig");
const WorldProvider = @import("WorldProvider.zig");

const WorldProviderSky = @This();

pub const Base = WorldProvider;

base: WorldProvider,

/// java: WorldProviderSky.<init>()V
pub fn init(gpa: std.mem.Allocator) !*WorldProviderSky {
    const self = try gpa.create(WorldProviderSky);
    self.* = .{ .base = .init(gpa, .sky) };
    return self;
}

/// java: WorldProviderSky.registerWorldChunkManager()V
pub fn registerWorldChunkManager(self: *WorldProviderSky) !void {
    const provider = &self.base;
    const manager = try provider.gpa.create(WorldChunkManagerHell);
    manager.* = .init(provider.gpa, BiomeGenBase.sky, 0.5, 0.0);
    provider.freeChunkManager();
    provider.world_chunk_mgr = &manager.base;
    provider.world_type = 1;
}

/// java: WorldProviderSky.getChunkProvider()LIChunkProvider;
pub fn getChunkProvider(self: *WorldProviderSky) !IChunkProvider {
    const provider = &self.base;
    try provider.generators.ensureUnusedCapacity(provider.gpa, 1);
    const generator = try provider.gpa.create(ChunkProviderSky);
    generator.init(provider.world_obj.?, provider.world_obj.?.getRandomSeed());
    provider.generators.appendAssumeCapacity(.{ .sky = generator });
    return .from(ChunkProviderSky, generator);
}

/// java: WorldProviderSky.calculateCelestialAngle(JF)F
pub fn calculateCelestialAngle(_: *WorldProviderSky, _: i64, _: f32) f32 {
    return 0.0;
}

/// java: WorldProviderSky.calcSunriseSunsetColors(FF)[F
pub fn calcSunriseSunsetColors(_: *WorldProviderSky, _: f32, _: f32) ?*[4]f32 {
    return null;
}

/// java: WorldProviderSky.func_4096_a(FF)LVec3D;
pub fn func_4096_a(_: *WorldProviderSky, angle: f32, _: f32) Vec3D {
    const color: i32 = 8421536;
    var day = MathHelper.cos(angle * @as(f32, std.math.pi) * 2.0) * 2.0 + 0.5;
    if (day < 0.0) {
        day = 0.0;
    }

    if (day > 1.0) {
        day = 1.0;
    }

    var r = @as(f32, @floatFromInt((color >> 16) & 255)) / 255.0;
    var g = @as(f32, @floatFromInt((color >> 8) & 255)) / 255.0;
    var b = @as(f32, @floatFromInt(color & 255)) / 255.0;
    r *= day * 0.94 + 0.06;
    g *= day * 0.94 + 0.06;
    b *= day * 0.91 + 0.09;
    return .createVector(r, g, b);
}

/// java: WorldProviderSky.func_28112_c()Z
pub fn func_28112_c(_: *WorldProviderSky) bool {
    return false;
}

/// java: WorldProviderSky.getCloudHeight()F
pub fn getCloudHeight(_: *WorldProviderSky) f32 {
    return 8.0;
}

/// java: WorldProviderSky.canCoordinateBeSpawn(II)Z
pub fn canCoordinateBeSpawn(self: *WorldProviderSky, x: i32, z: i32) bool {
    const id = self.base.world_obj.?.getFirstUncoveredBlock(x, z);
    return if (id == 0) false else oop.virtual(Material, "getIsSolid", Block.blocksList[@intCast(id)].?.block_material, .{});
}
