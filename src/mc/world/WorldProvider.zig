const Vec3D = @import("../util/Vec3D.zig");
const WorldChunkManager = @import("../worldgen/WorldChunkManager.zig");
const IChunkProvider = @import("IChunkProvider.zig");
const World = @import("World.zig");

const WorldProvider = @This();

world_type: WorldType = .default,
has_no_sky: bool = false,
is_hell: bool = false, // TODO(port: worldprovider): `instanceof WorldProviderHell`
light_brightness_table: [16]f32 = @splat(0), // java: lightBrightnessTable
world_chunk_mgr: ?*WorldChunkManager = null, // java: worldChunkMgr
// `calculateCelestialAngle` until WorldProvider is ported (tests only).
celestial_angle: ?*const fn (i64, f32) f32 = null,

pub const WorldType = enum(i8) {
    default = 0,
    larger_biomes = 1,
    flattened = 2,
};

pub fn init(_: *WorldProvider, _: *World) void {
    @panic("TODO(port: worldprovider)");
}

// TODO(port: worldprovider) what World calls.
pub fn worldChunkMgr(self: *WorldProvider) *WorldChunkManager {
    return self.world_chunk_mgr orelse @panic("TODO(port: worldprovider)");
}
pub fn getProviderForDimension(_: i32) *WorldProvider {
    @panic("TODO(port: worldprovider)");
}
pub fn getChunkProvider(_: *WorldProvider) ?IChunkProvider {
    @panic("TODO(port: worldprovider)");
}
pub fn canCoordinateBeSpawn(_: *WorldProvider, _: i32, _: i32) bool {
    @panic("TODO(port: worldprovider)");
}
pub fn calculateCelestialAngle(self: *WorldProvider, time: i64, partial: f32) f32 {
    const angle = self.celestial_angle orelse @panic("TODO(port: worldprovider)");
    return angle(time, partial);
}
pub fn func_4096_a(_: *WorldProvider, _: f32, _: f32) Vec3D {
    @panic("TODO(port: worldprovider)");
}
