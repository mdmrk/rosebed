const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const EnumSkyBlock = @import("../util/EnumSkyBlock.zig").EnumSkyBlock;
const Chunk = @import("Chunk.zig");
const World = @import("World.zig");

const MetadataChunkBlock = @This();

sky_block: EnumSkyBlock, // java: field_1299_a
min_x: i32,
min_y: i32,
min_z: i32,
max_x: i32,
max_y: i32,
max_z: i32,

/// java: MetadataChunkBlock.<init>(LEnumSkyBlock;IIIIII)V
pub fn init(sky_block: EnumSkyBlock, min_x: i32, min_y: i32, min_z: i32, max_x: i32, max_y: i32, max_z: i32) MetadataChunkBlock {
    return .{ .sky_block = sky_block, .min_x = min_x, .min_y = min_y, .min_z = min_z, .max_x = max_x, .max_y = max_y, .max_z = max_z };
}

/// java: MetadataChunkBlock.func_4127_a(LWorld;)V
pub fn updateLight(self: *MetadataChunkBlock, world: *World) void {
    const size_x = self.max_x -% self.min_x +% 1;
    const size_y = self.max_y -% self.min_y +% 1;
    const size_z = self.max_z -% self.min_z +% 1;
    const volume = size_x *% size_y *% size_z;
    if (volume > 32768) {
        std.debug.print("Light too large, skipping!\n", .{});
        return;
    }

    var x = self.min_x;
    while (x <= self.max_x) : (x +%= 1) {
        var z = self.min_z;
        while (z <= self.max_z) : (z +%= 1) {
            // b1.7.3 meant to cache this per chunk but never sets the cache's flag.
            var loaded = world.doChunksNearChunkExist(x, 0, z, 1);
            if (loaded) {
                const chunk = world.getChunkFromChunkCoords(x >> 4, z >> 4);
                if (oop.virtual(Chunk, "isEmpty", chunk, .{})) {
                    loaded = false;
                }
            }

            if (loaded) {
                if (self.min_y < 0) {
                    self.min_y = 0;
                }

                if (self.max_y >= 128) {
                    self.max_y = 127;
                }

                var y = self.min_y;
                while (y <= self.max_y) : (y +%= 1) {
                    self.updateBlock(world, x, y, z);
                }
            }
        }
    }
}

// The body of the innermost loop of func_4127_a.
fn updateBlock(self: *MetadataChunkBlock, world: *World, x: i32, y: i32, z: i32) void {
    const kind = self.sky_block;
    const saved = world.getSavedLightValue(kind, x, y, z);
    const id: usize = @intCast(world.getBlockId(x, y, z));
    var opacity = Block.lightOpacity[id];
    if (opacity == 0) {
        opacity = 1;
    }

    var emitted: i32 = 0;
    if (kind == .sky) {
        if (world.canExistingBlockSeeTheSky(x, y, z)) {
            emitted = 15;
        }
    } else if (kind == .block) {
        emitted = Block.lightValue[id];
    }

    var light: i32 = undefined;
    if (opacity >= 15 and emitted == 0) {
        light = 0;
    } else {
        const west = world.getSavedLightValue(kind, x -% 1, y, z);
        const east = world.getSavedLightValue(kind, x +% 1, y, z);
        const down = world.getSavedLightValue(kind, x, y -% 1, z);
        const up = world.getSavedLightValue(kind, x, y +% 1, z);
        const north = world.getSavedLightValue(kind, x, y, z -% 1);
        const south = world.getSavedLightValue(kind, x, y, z +% 1);
        light = west;
        if (east > west) {
            light = east;
        }

        if (down > light) {
            light = down;
        }

        if (up > light) {
            light = up;
        }

        if (north > light) {
            light = north;
        }

        if (south > light) {
            light = south;
        }

        light -%= opacity;
        if (light < 0) {
            light = 0;
        }

        if (emitted > light) {
            light = emitted;
        }
    }

    if (saved != light) {
        world.setLightValue(kind, x, y, z, light);
        var spread = light -% 1;
        if (spread < 0) {
            spread = 0;
        }

        world.neighborLightPropagationChanged(kind, x -% 1, y, z, spread);
        world.neighborLightPropagationChanged(kind, x, y -% 1, z, spread);
        world.neighborLightPropagationChanged(kind, x, y, z -% 1, spread);
        if (x +% 1 >= self.max_x) {
            world.neighborLightPropagationChanged(kind, x +% 1, y, z, spread);
        }

        if (y +% 1 >= self.max_y) {
            world.neighborLightPropagationChanged(kind, x, y +% 1, z, spread);
        }

        if (z +% 1 >= self.max_z) {
            world.neighborLightPropagationChanged(kind, x, y, z +% 1, spread);
        }
    }
}

/// java: MetadataChunkBlock.func_866_a(IIIIII)Z
pub fn expand(self: *MetadataChunkBlock, x0_in: i32, y0_in: i32, z0_in: i32, x1_in: i32, y1_in: i32, z1_in: i32) bool {
    var x0 = x0_in;
    var y0 = y0_in;
    var z0 = z0_in;
    var x1 = x1_in;
    var y1 = y1_in;
    var z1 = z1_in;
    if (x0 >= self.min_x and y0 >= self.min_y and z0 >= self.min_z and x1 <= self.max_x and y1 <= self.max_y and z1 <= self.max_z) {
        return true;
    } else {
        const margin: i32 = 1;
        if (x0 >= self.min_x -% margin and y0 >= self.min_y -% margin and z0 >= self.min_z -% margin and x1 <= self.max_x +% margin and y1 <= self.max_y +% margin and z1 <= self.max_z +% margin) {
            const size_x = self.max_x -% self.min_x;
            const size_y = self.max_y -% self.min_y;
            const size_z = self.max_z -% self.min_z;
            if (x0 > self.min_x) {
                x0 = self.min_x;
            }

            if (y0 > self.min_y) {
                y0 = self.min_y;
            }

            if (z0 > self.min_z) {
                z0 = self.min_z;
            }

            if (x1 < self.max_x) {
                x1 = self.max_x;
            }

            if (y1 < self.max_y) {
                y1 = self.max_y;
            }

            if (z1 < self.max_z) {
                z1 = self.max_z;
            }

            const new_x = x1 -% x0;
            const new_y = y1 -% y0;
            const new_z = z1 -% z0;
            const old_volume = size_x *% size_y *% size_z;
            const new_volume = new_x *% new_y *% new_z;
            if (new_volume -% old_volume <= 2) {
                self.min_x = x0;
                self.min_y = y0;
                self.min_z = z0;
                self.max_x = x1;
                self.max_y = y1;
                self.max_z = z1;
                return true;
            }
        }

        return false;
    }
}
