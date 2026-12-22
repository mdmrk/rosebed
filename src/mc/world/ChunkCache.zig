const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const Chunk = @import("Chunk.zig");
const IBlockAccess = @import("IBlockAccess.zig");
const World = @import("World.zig");

const ChunkCache = @This();

const TileEntity = IBlockAccess.TileEntity;
const WorldChunkManager = IBlockAccess.WorldChunkManager;

chunk_x: i32,
chunk_z: i32,
// `chunkArray.length` and the length of each of its rows.
size_x: i32,
size_z: i32,
chunk_array: []?*Chunk,
world_obj: *World,

/// java: ChunkCache.<init>(LWorld;IIIIII)V
pub fn init(gpa: std.mem.Allocator, world: *World, x0: i32, _: i32, z0: i32, x1: i32, _: i32, z1: i32) !ChunkCache {
    const chunk_x = x0 >> 4;
    const chunk_z = z0 >> 4;
    const max_x = x1 >> 4;
    const max_z = z1 >> 4;
    const size_x = max_x -% chunk_x +% 1;
    const size_z = max_z -% chunk_z +% 1;
    const array = try gpa.alloc(?*Chunk, @intCast(size_x * size_z));
    @memset(array, null);
    var self: ChunkCache = .{ .chunk_x = chunk_x, .chunk_z = chunk_z, .size_x = size_x, .size_z = size_z, .chunk_array = array, .world_obj = world };

    var x = chunk_x;
    while (x <= max_x) : (x +%= 1) {
        var z = chunk_z;
        while (z <= max_z) : (z +%= 1) {
            self.slot(x -% chunk_x, z -% chunk_z).* = world.getChunkFromChunkCoords(x, z);
        }
    }
    return self;
}

pub fn deinit(self: *ChunkCache, gpa: std.mem.Allocator) void {
    gpa.free(self.chunk_array);
}

// `chunkArray[i][k]`, with both of Java's bounds checks.
fn slot(self: *ChunkCache, i: i32, k: i32) *?*Chunk {
    std.debug.assert(i >= 0 and i < self.size_x and k >= 0 and k < self.size_z);
    return &self.chunk_array[@intCast(i * self.size_z + k)];
}

/// java: ChunkCache.getBlockId(III)I
pub fn getBlockId(self: *ChunkCache, x: i32, y: i32, z: i32) i32 {
    if (y < 0) {
        return 0;
    } else if (y >= 128) {
        return 0;
    } else {
        const i = (x >> 4) -% self.chunk_x;
        const k = (z >> 4) -% self.chunk_z;
        if (i >= 0 and i < self.size_x and k >= 0 and k < self.size_z) {
            const chunk = self.slot(i, k).*;
            return if (chunk == null) 0 else oop.virtual(Chunk, "getBlockID", chunk.?, .{ x & 15, y, z & 15 });
        } else {
            return 0;
        }
    }
}

/// java: ChunkCache.getBlockTileEntity(III)LTileEntity;
pub fn getBlockTileEntity(self: *ChunkCache, x: i32, y: i32, z: i32) ?*TileEntity {
    const i = (x >> 4) -% self.chunk_x;
    const k = (z >> 4) -% self.chunk_z;
    return oop.virtual(Chunk, "getChunkBlockTileEntity", self.slot(i, k).*.?, .{ x & 15, y, z & 15 });
}

/// java: ChunkCache.getBrightness(IIII)F
pub fn getBrightness(self: *ChunkCache, x: i32, y: i32, z: i32, min_light: i32) f32 {
    var light = self.getLightValue(x, y, z);
    if (light < min_light) {
        light = min_light;
    }

    return self.world_obj.worldProvider().light_brightness_table[@intCast(light)];
}

/// java: ChunkCache.getLightBrightness(III)F
pub fn getLightBrightness(self: *ChunkCache, x: i32, y: i32, z: i32) f32 {
    return self.world_obj.worldProvider().light_brightness_table[@intCast(self.getLightValue(x, y, z))];
}

/// java: ChunkCache.getLightValue(III)I
pub fn getLightValue(self: *ChunkCache, x: i32, y: i32, z: i32) i32 {
    return self.getLightValueExt(x, y, z, true);
}

/// java: ChunkCache.getLightValueExt(IIIZ)I
pub fn getLightValueExt(self: *ChunkCache, x: i32, y: i32, z: i32, neighbors: bool) i32 {
    // z is inclusive at the top and x is not, as in b1.7.3.
    if (x >= -32000000 and z >= -32000000 and x < 32000000 and z <= 32000000) {
        if (neighbors) {
            const id = self.getBlockId(x, y, z);
            if (id == Blocks.id.stairSingle or id == Blocks.id.tilledField or id == Blocks.id.stairCompactPlanks or id == Blocks.id.stairCompactCobblestone) {
                var light = self.getLightValueExt(x, y +% 1, z, false);
                const east = self.getLightValueExt(x +% 1, y, z, false);
                const west = self.getLightValueExt(x -% 1, y, z, false);
                const south = self.getLightValueExt(x, y, z +% 1, false);
                const north = self.getLightValueExt(x, y, z -% 1, false);
                if (east > light) {
                    light = east;
                }

                if (west > light) {
                    light = west;
                }

                if (south > light) {
                    light = south;
                }

                if (north > light) {
                    light = north;
                }

                return light;
            }
        }

        if (y < 0) {
            return 0;
        } else if (y >= 128) {
            var light = 15 -% self.world_obj.skylight_subtracted;
            if (light < 0) {
                light = 0;
            }

            return light;
        } else {
            const i = (x >> 4) -% self.chunk_x;
            const k = (z >> 4) -% self.chunk_z;
            return oop.virtual(Chunk, "getBlockLightValue", self.slot(i, k).*.?, .{ x & 15, y, z & 15, self.world_obj.skylight_subtracted });
        }
    } else {
        return 15;
    }
}

/// java: ChunkCache.getBlockMetadata(III)I
pub fn getBlockMetadata(self: *ChunkCache, x: i32, y: i32, z: i32) i32 {
    if (y < 0) {
        return 0;
    } else if (y >= 128) {
        return 0;
    } else {
        const i = (x >> 4) -% self.chunk_x;
        const k = (z >> 4) -% self.chunk_z;
        return oop.virtual(Chunk, "getBlockMetadata", self.slot(i, k).*.?, .{ x & 15, y, z & 15 });
    }
}

/// java: ChunkCache.getBlockMaterial(III)LMaterial;
pub fn getBlockMaterial(self: *ChunkCache, x: i32, y: i32, z: i32) *Material {
    const id = self.getBlockId(x, y, z);
    return if (id == 0) Material.air else Block.blocksList[@intCast(id)].?.block_material;
}

/// java: ChunkCache.getWorldChunkManager()LWorldChunkManager;
pub fn getWorldChunkManager(self: *ChunkCache) *WorldChunkManager {
    return self.world_obj.getWorldChunkManager();
}

/// java: ChunkCache.isBlockOpaqueCube(III)Z
pub fn isBlockOpaqueCube(self: *ChunkCache, x: i32, y: i32, z: i32) bool {
    const block = Block.blocksList[@intCast(self.getBlockId(x, y, z))];
    return if (block == null) false else oop.virtual(Block, "isOpaqueCube", block.?, .{});
}

/// java: ChunkCache.isBlockNormalCube(III)Z
pub fn isBlockNormalCube(self: *ChunkCache, x: i32, y: i32, z: i32) bool {
    const block = Block.blocksList[@intCast(self.getBlockId(x, y, z))];
    return if (block == null) false else oop.virtual(Material, "getIsSolid", block.?.block_material, .{}) and oop.virtual(Block, "renderAsNormalBlock", block.?, .{});
}
