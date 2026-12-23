const std = @import("std");

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Vec3D = @import("../util/Vec3D.zig");
const BiomeGenBase = @import("../worldgen/BiomeGenBase.zig");
const ChunkProviderHell = @import("../worldgen/ChunkProviderHell.zig");
const WorldChunkManagerHell = @import("../worldgen/WorldChunkManagerHell.zig");
const IChunkProvider = @import("IChunkProvider.zig");
const WorldProvider = @import("WorldProvider.zig");

const WorldProviderHell = @This();

pub const Base = WorldProvider;

base: WorldProvider,

/// java: WorldProviderHell.<init>()V
pub fn init(gpa: std.mem.Allocator) !*WorldProviderHell {
    const self = try gpa.create(WorldProviderHell);
    self.* = .{ .base = .init(gpa, .hell) };
    return self;
}

/// java: WorldProviderHell.registerWorldChunkManager()V
pub fn registerWorldChunkManager(self: *WorldProviderHell) !void {
    const provider = &self.base;
    const manager = try provider.gpa.create(WorldChunkManagerHell);
    manager.* = .init(provider.gpa, BiomeGenBase.hell, 1.0, 0.0);
    provider.freeChunkManager();
    provider.world_chunk_mgr = &manager.base;
    provider.is_nether = true;
    provider.is_hell_world = true;
    provider.has_no_sky = true;
    provider.world_type = -1;
}

/// java: WorldProviderHell.func_4096_a(FF)LVec3D;
pub fn func_4096_a(_: *WorldProviderHell, _: f32, _: f32) Vec3D {
    return .createVector(@as(f32, 0.2), @as(f32, 0.03), @as(f32, 0.03));
}

/// java: WorldProviderHell.generateLightBrightnessTable()V
pub fn generateLightBrightnessTable(self: *WorldProviderHell) void {
    const base: f32 = 0.1;

    var i: i32 = 0;
    while (i <= 15) : (i += 1) {
        const dark = 1.0 - @as(f32, @floatFromInt(i)) / 15.0;
        self.base.light_brightness_table[@intCast(i)] = (1.0 - dark) / (dark * 3.0 + 1.0) * (1.0 - base) + base;
    }
}

/// java: WorldProviderHell.getChunkProvider()LIChunkProvider;
pub fn getChunkProvider(self: *WorldProviderHell) !IChunkProvider {
    const provider = &self.base;
    try provider.generators.ensureUnusedCapacity(provider.gpa, 1);
    const generator = try provider.gpa.create(ChunkProviderHell);
    generator.init(provider.world_obj.?, provider.world_obj.?.getRandomSeed());
    provider.generators.appendAssumeCapacity(.{ .hell = generator });
    return .from(ChunkProviderHell, generator);
}

/// java: WorldProviderHell.canCoordinateBeSpawn(II)Z
pub fn canCoordinateBeSpawn(self: *WorldProviderHell, x: i32, z: i32) bool {
    const id = self.base.world_obj.?.getFirstUncoveredBlock(x, z);
    return if (id == Blocks.id.bedrock) false else (if (id == 0) false else Block.opaqueCubeLookup[@intCast(id)]);
}

/// java: WorldProviderHell.calculateCelestialAngle(JF)F
pub fn calculateCelestialAngle(_: *WorldProviderHell, _: i64, _: f32) f32 {
    return 0.5;
}

/// java: WorldProviderHell.canRespawnHere()Z
pub fn canRespawnHere(_: *WorldProviderHell) bool {
    return false;
}
