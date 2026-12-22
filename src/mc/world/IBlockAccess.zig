const side = @import("mc_options").side;

const Material = @import("../block/Material.zig");

pub const TileEntity = @import("../block/TileEntity.zig");
// TODO(port: biomes)
pub const WorldChunkManager = opaque {
    pub fn func_4069_a(_: *WorldChunkManager, _: i32, _: i32, _: i32, _: i32) void {
        @panic("TODO(port: biomes)");
    }

    pub fn temperature(_: *WorldChunkManager, _: usize) f64 {
        @panic("TODO(port: biomes)");
    }

    pub fn humidity(_: *WorldChunkManager, _: usize) f64 {
        @panic("TODO(port: biomes)");
    }
};

const IBlockAccess = @This();

const client = side == .client;

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    getBlockId: *const fn (*anyopaque, i32, i32, i32) i32,
    getBlockTileEntity: *const fn (*anyopaque, i32, i32, i32) ?*TileEntity,
    getBrightness: if (client) *const fn (*anyopaque, i32, i32, i32, i32) f32 else void,
    getLightBrightness: if (client) *const fn (*anyopaque, i32, i32, i32) f32 else void,
    getBlockMetadata: *const fn (*anyopaque, i32, i32, i32) i32,
    getBlockMaterial: *const fn (*anyopaque, i32, i32, i32) *Material,
    isBlockOpaqueCube: if (client) *const fn (*anyopaque, i32, i32, i32) bool else void,
    isBlockNormalCube: *const fn (*anyopaque, i32, i32, i32) bool,
    getWorldChunkManager: if (client) *const fn (*anyopaque) *WorldChunkManager else void,
};

pub fn from(comptime T: type, impl: *T) IBlockAccess {
    const gen = struct {
        fn call_getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
            return T.getBlockId(@ptrCast(@alignCast(p)), x, y, z);
        }
        fn call_getBlockTileEntity(p: *anyopaque, x: i32, y: i32, z: i32) ?*TileEntity {
            return T.getBlockTileEntity(@ptrCast(@alignCast(p)), x, y, z);
        }
        fn call_getBrightness(p: *anyopaque, x: i32, y: i32, z: i32, w: i32) f32 {
            return T.getBrightness(@ptrCast(@alignCast(p)), x, y, z, w);
        }
        fn call_getLightBrightness(p: *anyopaque, x: i32, y: i32, z: i32) f32 {
            return T.getLightBrightness(@ptrCast(@alignCast(p)), x, y, z);
        }
        fn call_getBlockMetadata(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
            return T.getBlockMetadata(@ptrCast(@alignCast(p)), x, y, z);
        }
        fn call_getBlockMaterial(p: *anyopaque, x: i32, y: i32, z: i32) *Material {
            return T.getBlockMaterial(@ptrCast(@alignCast(p)), x, y, z);
        }
        fn call_isBlockOpaqueCube(p: *anyopaque, x: i32, y: i32, z: i32) bool {
            return T.isBlockOpaqueCube(@ptrCast(@alignCast(p)), x, y, z);
        }
        fn call_isBlockNormalCube(p: *anyopaque, x: i32, y: i32, z: i32) bool {
            return T.isBlockNormalCube(@ptrCast(@alignCast(p)), x, y, z);
        }
        fn call_getWorldChunkManager(p: *anyopaque) *WorldChunkManager {
            return T.getWorldChunkManager(@ptrCast(@alignCast(p)));
        }
        const vtable: VTable = .{
            .getBlockId = call_getBlockId,
            .getBlockTileEntity = call_getBlockTileEntity,
            .getBrightness = if (client) call_getBrightness else {},
            .getLightBrightness = if (client) call_getLightBrightness else {},
            .getBlockMetadata = call_getBlockMetadata,
            .getBlockMaterial = call_getBlockMaterial,
            .isBlockOpaqueCube = if (client) call_isBlockOpaqueCube else {},
            .isBlockNormalCube = call_isBlockNormalCube,
            .getWorldChunkManager = if (client) call_getWorldChunkManager else {},
        };
    };
    return .{ .ptr = impl, .vtable = &gen.vtable };
}

/// java: IBlockAccess.getBlockId(III)I
pub fn getBlockId(self: IBlockAccess, x: i32, y: i32, z: i32) i32 {
    return self.vtable.getBlockId(self.ptr, x, y, z);
}

/// java: IBlockAccess.getBlockTileEntity(III)LTileEntity;
pub fn getBlockTileEntity(self: IBlockAccess, x: i32, y: i32, z: i32) ?*TileEntity {
    return self.vtable.getBlockTileEntity(self.ptr, x, y, z);
}

/// java: IBlockAccess.getBrightness(IIII)F
pub fn getBrightness(self: IBlockAccess, x: i32, y: i32, z: i32, min_light: i32) f32 {
    if (comptime !client) unreachable; // client-only method
    return self.vtable.getBrightness(self.ptr, x, y, z, min_light);
}

/// java: IBlockAccess.getLightBrightness(III)F
pub fn getLightBrightness(self: IBlockAccess, x: i32, y: i32, z: i32) f32 {
    if (comptime !client) unreachable; // client-only method
    return self.vtable.getLightBrightness(self.ptr, x, y, z);
}

/// java: IBlockAccess.getBlockMetadata(III)I
pub fn getBlockMetadata(self: IBlockAccess, x: i32, y: i32, z: i32) i32 {
    return self.vtable.getBlockMetadata(self.ptr, x, y, z);
}

/// java: IBlockAccess.getBlockMaterial(III)LMaterial;
pub fn getBlockMaterial(self: IBlockAccess, x: i32, y: i32, z: i32) *Material {
    return self.vtable.getBlockMaterial(self.ptr, x, y, z);
}

/// java: IBlockAccess.isBlockOpaqueCube(III)Z
pub fn isBlockOpaqueCube(self: IBlockAccess, x: i32, y: i32, z: i32) bool {
    if (comptime !client) unreachable; // client-only method
    return self.vtable.isBlockOpaqueCube(self.ptr, x, y, z);
}

/// java: IBlockAccess.isBlockNormalCube(III)Z
pub fn isBlockNormalCube(self: IBlockAccess, x: i32, y: i32, z: i32) bool {
    return self.vtable.isBlockNormalCube(self.ptr, x, y, z);
}

/// java: IBlockAccess.getWorldChunkManager()LWorldChunkManager;
pub fn getWorldChunkManager(self: IBlockAccess) *WorldChunkManager {
    if (comptime !client) unreachable; // client-only method
    return self.vtable.getWorldChunkManager(self.ptr);
}
