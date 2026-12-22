const World = @import("World.zig");

const WorldProvider = @This();

world_type: WorldType = .default,
has_no_sky: bool = false,

pub const WorldType = enum(i8) {
    default = 0,
    larger_biomes = 1,
    flattened = 2,
};

pub fn init(_: *WorldProvider, _: *World) void {
    @panic("TODO(port: worldprovider)");
}
