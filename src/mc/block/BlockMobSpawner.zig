const std = @import("std");

const Block = @import("Block.zig");
const BlockContainer = @import("BlockContainer.zig");
const Material = @import("Material.zig");
const TileEntityMobSpawner = @import("TileEntityMobSpawner.zig");

const BlockMobSpawner = @This();

pub const Base = BlockContainer;

base: BlockContainer,

/// java: BlockMobSpawner.<init>(II)V
pub fn init(self: *BlockMobSpawner, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.rock);
}

/// java: BlockMobSpawner.getBlockEntity()LTileEntity;
pub fn getBlockEntity(_: *BlockMobSpawner) ?*BlockContainer.TileEntity {
    const tile = TileEntityMobSpawner.init(std.heap.smp_allocator) catch @panic("OOM");
    return &tile.base;
}

/// java: BlockMobSpawner.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockMobSpawner, _: i32, _: anytype) i32 {
    return 0;
}

/// java: BlockMobSpawner.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockMobSpawner, _: anytype) i32 {
    return 0;
}

/// java: BlockMobSpawner.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockMobSpawner) bool {
    return false;
}
