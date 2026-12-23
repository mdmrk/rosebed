const World = @import("World.zig");

const WorldProvider = @This();

world_type: WorldType = .default,
has_no_sky: bool = false,
is_hell: bool = false, // TODO(port: worldprovider): `instanceof WorldProviderHell`
light_brightness_table: [16]f32 = @splat(0), // java: lightBrightnessTable

pub const WorldType = enum(i8) {
    default = 0,
    larger_biomes = 1,
    flattened = 2,
};

pub fn init(_: *WorldProvider, _: *World) void {
    @panic("TODO(port: worldprovider)");
}
