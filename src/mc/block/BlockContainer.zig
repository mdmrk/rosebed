const oop = @import("java").oop;

const World = @import("../world/World.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockContainer = @This();

pub const Base = Block;

base: Block,

pub const TileEntity = IBlockAccess.TileEntity;

/// java: BlockContainer.<init>(ILMaterial;)V
pub fn init(self: *BlockContainer, kind: Block.Kind, id: i32, material: *Material) void {
    self.base.init(kind, id, material);
    Block.isBlockContainer[@intCast(id)] = true;
}

/// java: BlockContainer.<init>(IILMaterial;)V
pub fn initWithTexture(self: *BlockContainer, kind: Block.Kind, id: i32, texture: i32, material: *Material) void {
    self.base.initWithTexture(kind, id, texture, material);
    Block.isBlockContainer[@intCast(id)] = true;
}

/// java: BlockContainer.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockContainer, world: *World, x: i32, y: i32, z: i32) void {
    oop.super(BlockContainer, "onBlockAdded", self, .{ world, x, y, z });
    world.setBlockTileEntity(x, y, z, oop.virtual(BlockContainer, "getBlockEntity", self, .{}));
}

/// java: BlockContainer.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(self: *BlockContainer, world: *World, x: i32, y: i32, z: i32) void {
    oop.super(BlockContainer, "onBlockRemoval", self, .{ world, x, y, z });
    world.removeBlockTileEntity(x, y, z);
}

/// java: BlockContainer.getBlockEntity()LTileEntity;
pub fn getBlockEntity(self: *BlockContainer) ?*TileEntity {
    _ = self;
    return null;
}
