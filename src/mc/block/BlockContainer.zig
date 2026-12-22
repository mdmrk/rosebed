const oop = @import("java").oop;

const World = @import("../world/World.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockContainer = @This();

pub const Base = Block;

base: Block,

// TODO(port: TileEntity) The entity type itself is not ported; the world accessors use the
// opaque declaration that already exists in IBlockAccess.zig, so the abstract factory below
// has nothing concrete to hand out yet.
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
    world.setBlockTileEntity(x, y, z, self.getBlockEntity());
}

/// java: BlockContainer.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(self: *BlockContainer, world: *World, x: i32, y: i32, z: i32) void {
    oop.super(BlockContainer, "onBlockRemoval", self, .{ world, x, y, z });
    // TODO(port: TileEntity) World.removeBlockTileEntity has no ported declaration yet.
}

/// java: BlockContainer.getBlockEntity()LTileEntity;
pub fn getBlockEntity(self: *BlockContainer) ?*TileEntity {
    _ = self;
    return null;
}
