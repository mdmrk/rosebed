const std = @import("std");

const java = @import("java");
const int = java.int;

const TileEntity = @import("../block/TileEntity.zig");
const Entity = @import("../entity/Entity.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const EnumSkyBlock = @import("../util/EnumSkyBlock.zig").EnumSkyBlock;
const Chunk = @import("Chunk.zig");
const World = @import("World.zig");

const EmptyChunk = @This();

pub const Base = Chunk;

base: Chunk,

/// java: EmptyChunk.<init>(LWorld;II)V
pub fn init(gpa: std.mem.Allocator, world: *World, x: i32, z: i32) !*EmptyChunk {
    const self = try gpa.create(EmptyChunk);
    errdefer gpa.destroy(self);
    self.* = .{ .base = try Chunk.initValue(gpa, world, x, z) };
    self.base.kind = .empty_chunk;
    self.base.never_save = true;
    return self;
}

// As Chunk.initBlocks: takes over `blocks`; on error the caller still owns it.
/// java: EmptyChunk.<init>(LWorld;[BII)V
pub fn initBlocks(gpa: std.mem.Allocator, world: *World, blocks: []i8, x: i32, z: i32) !*EmptyChunk {
    const self = try gpa.create(EmptyChunk);
    errdefer gpa.destroy(self);
    self.* = .{ .base = try Chunk.initBlocksValue(gpa, world, blocks, x, z) };
    self.base.kind = .empty_chunk;
    self.base.never_save = true;
    return self;
}

/// java: EmptyChunk.isAtLocation(II)Z
pub fn isAtLocation(self: *EmptyChunk, x: i32, z: i32) bool {
    return x == self.base.x_position and z == self.base.z_position;
}

/// java: EmptyChunk.getHeightValue(II)I
pub fn getHeightValue(_: *EmptyChunk, _: i32, _: i32) i32 {
    return 0;
}

/// java: EmptyChunk.func_1014_a()V
/// java: EmptyChunk.func_348_a()V
pub fn func_1014_a(_: *EmptyChunk) void {}

/// java: EmptyChunk.generateHeightMap()V
pub fn generateHeightMap(_: *EmptyChunk) void {}

/// java: EmptyChunk.func_1024_c()V
pub fn generateSkylightMap(_: *EmptyChunk) void {}

/// java: EmptyChunk.func_4143_d()V
/// java: EmptyChunk.func_4053_c()V
pub fn func_4143_d(_: *EmptyChunk) void {}

/// java: EmptyChunk.getBlockID(III)I
pub fn getBlockID(_: *EmptyChunk, _: i32, _: i32, _: i32) i32 {
    return 0;
}

/// java: EmptyChunk.setBlockIDWithMetadata(IIIII)Z
pub fn setBlockIDWithMetadata(_: *EmptyChunk, _: i32, _: i32, _: i32, _: i32, _: i32) bool {
    return true;
}

/// java: EmptyChunk.setBlockID(IIII)Z
pub fn setBlockID(_: *EmptyChunk, _: i32, _: i32, _: i32, _: i32) bool {
    return true;
}

/// java: EmptyChunk.getBlockMetadata(III)I
pub fn getBlockMetadata(_: *EmptyChunk, _: i32, _: i32, _: i32) i32 {
    return 0;
}

/// java: EmptyChunk.setBlockMetadata(IIII)V
pub fn setBlockMetadata(_: *EmptyChunk, _: i32, _: i32, _: i32, _: i32) void {}

/// java: EmptyChunk.getSavedLightValue(LEnumSkyBlock;III)I
pub fn getSavedLightValue(_: *EmptyChunk, _: EnumSkyBlock, _: i32, _: i32, _: i32) i32 {
    return 0;
}

/// java: EmptyChunk.setLightValue(LEnumSkyBlock;IIII)V
pub fn setLightValue(_: *EmptyChunk, _: EnumSkyBlock, _: i32, _: i32, _: i32, _: i32) void {}

/// java: EmptyChunk.getBlockLightValue(IIII)I
pub fn getBlockLightValue(_: *EmptyChunk, _: i32, _: i32, _: i32, _: i32) i32 {
    return 0;
}

/// java: EmptyChunk.addEntity(LEntity;)V
pub fn addEntity(_: *EmptyChunk, _: *Entity) std.mem.Allocator.Error!void {}

/// java: EmptyChunk.removeEntity(LEntity;)V
pub fn removeEntity(_: *EmptyChunk, _: *Entity) void {}

/// java: EmptyChunk.removeEntityAtIndex(LEntity;I)V
pub fn removeEntityAtIndex(_: *EmptyChunk, _: *Entity, _: i32) void {}

/// java: EmptyChunk.canBlockSeeTheSky(III)Z
pub fn canBlockSeeTheSky(_: *EmptyChunk, _: i32, _: i32, _: i32) bool {
    return false;
}

/// java: EmptyChunk.getChunkBlockTileEntity(III)LTileEntity;
pub fn getChunkBlockTileEntity(_: *EmptyChunk, _: i32, _: i32, _: i32) ?*TileEntity {
    return null;
}

/// java: EmptyChunk.addTileEntity(LTileEntity;)V
pub fn addTileEntity(_: *EmptyChunk, _: *TileEntity) std.mem.Allocator.Error!void {}

/// java: EmptyChunk.setChunkBlockTileEntity(IIILTileEntity;)V
pub fn setChunkBlockTileEntity(_: *EmptyChunk, _: i32, _: i32, _: i32, _: *TileEntity) std.mem.Allocator.Error!void {}

/// java: EmptyChunk.removeChunkBlockTileEntity(III)V
pub fn removeChunkBlockTileEntity(_: *EmptyChunk, _: i32, _: i32, _: i32) void {}

/// java: EmptyChunk.onChunkLoad()V
pub fn onChunkLoad(_: *EmptyChunk) std.mem.Allocator.Error!void {}

/// java: EmptyChunk.onChunkUnload()V
pub fn onChunkUnload(_: *EmptyChunk) void {}

/// java: EmptyChunk.setChunkModified()V
pub fn setChunkModified(_: *EmptyChunk) void {}

/// java: EmptyChunk.getEntitiesWithinAABBForEntity(LEntity;LAxisAlignedBB;Ljava/util/List;)V
pub fn getEntitiesWithinAABBForEntity(_: *EmptyChunk, _: std.mem.Allocator, _: ?*Entity, _: *const AxisAlignedBB, _: *std.ArrayList(*Entity)) std.mem.Allocator.Error!void {}

/// java: EmptyChunk.getEntitiesOfTypeWithinAAAB(Ljava/lang/Class;LAxisAlignedBB;Ljava/util/List;)V
pub fn getEntitiesOfTypeWithinAAAB(_: *EmptyChunk, comptime _: type, _: std.mem.Allocator, _: *const AxisAlignedBB, _: *std.ArrayList(*Entity)) std.mem.Allocator.Error!void {}

/// java: EmptyChunk.needsSaving(Z)Z
pub fn needsSaving(_: *EmptyChunk, _: bool) bool {
    return false;
}

fn dataLength(x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32) i32 {
    const volume = (x1 -% x0) *% (y1 -% y0) *% (z1 -% z0);
    return volume +% int.idiv(volume, 2) *% 3;
}

// The client's: reads nothing and only reports the length.
/// java: EmptyChunk.setChunkData([BIIIIIII)I (client only)
pub fn setChunkData(_: *EmptyChunk, _: []const i8, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32, _: i32) i32 {
    return dataLength(x0, y0, z0, x1, y1, z1);
}

// The server's, which the client calls setChunkData: fills the range with zeros. It returns the
// length, not the new offset.
pub fn getChunkData(_: *EmptyChunk, out: []i8, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32, offset: i32) i32 {
    const length = dataLength(x0, y0, z0, x1, y1, z1);
    @memset(out[@intCast(offset)..@intCast(offset +% length)], 0);
    return length;
}

/// java: EmptyChunk.func_997_a(J)Ljava/util/Random;
pub fn getRandomWithSeed(self: *EmptyChunk, seed: i64) java.Random {
    const x = self.base.x_position;
    const z = self.base.z_position;
    const sum = self.base.world_obj.getRandomSeed() +%
        @as(i64, x *% x *% 4987142) +%
        @as(i64, x *% 5947611) +%
        @as(i64, z *% z) *% 4392871 +%
        @as(i64, z *% 389711);
    return .init(sum ^ seed);
}

/// java: EmptyChunk.func_21167_h()Z
pub fn isEmpty(_: *EmptyChunk) bool {
    return true;
}
