const java = @import("java");
const oop = java.oop;

const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockFlower = @This();

pub const Base = Block;

base: Block,

/// java: BlockFlower.<init>(II)V
pub fn init(self: *BlockFlower, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.init(kind, id, Material.plants);
    self.base.block_index_in_texture = texture;
    _ = self.base.setTickOnLoad(true);
    const inset: f32 = 0.2;
    self.base.setBlockBounds(0.5 - inset, 0.0, 0.5 - inset, 0.5 + inset, inset * 3.0, 0.5 + inset);
}

/// java: BlockFlower.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(self: *BlockFlower, world: *World, x: i32, y: i32, z: i32) bool {
    return oop.super(BlockFlower, "canPlaceBlockAt", self, .{ world, x, y, z }) and
        oop.virtual(BlockFlower, "canThisPlantGrowOnThisBlockID", self, .{world.getBlockId(x, y - 1, z)});
}

/// java: BlockFlower.canThisPlantGrowOnThisBlockID(I)Z
pub fn canThisPlantGrowOnThisBlockID(_: *BlockFlower, id: i32) bool {
    return id == Blocks.id.grass or id == Blocks.id.dirt or id == Blocks.id.tilledField;
}

/// java: BlockFlower.func_268_h(LWorld;III)V
pub fn checkAndDestroySelf(self: *BlockFlower, world: *World, x: i32, y: i32, z: i32) void {
    if (!oop.virtual(BlockFlower, "canBlockStay", self, .{ world, x, y, z })) {
        self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
        _ = world.setBlockWithNotify(x, y, z, 0);
    }
}

/// java: BlockFlower.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockFlower, world: *World, x: i32, y: i32, z: i32, id: i32) void {
    oop.super(BlockFlower, "onNeighborBlockChange", self, .{ world, x, y, z, id });
    self.checkAndDestroySelf(world, x, y, z);
}

/// java: BlockFlower.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockFlower, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    self.checkAndDestroySelf(world, x, y, z);
}

/// java: BlockFlower.canBlockStay(LWorld;III)Z
pub fn canBlockStay(self: *BlockFlower, world: *World, x: i32, y: i32, z: i32) bool {
    return (world.getFullBlockLightValue(x, y, z) >= 8 or world.canBlockSeeTheSky(x, y, z)) and
        oop.virtual(BlockFlower, "canThisPlantGrowOnThisBlockID", self, .{world.getBlockId(x, y - 1, z)});
}

/// java: BlockFlower.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockFlower, _: *World, _: i32, _: i32, _: i32) ?*AxisAlignedBB {
    return null;
}

/// java: BlockFlower.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockFlower) bool {
    return false;
}

/// java: BlockFlower.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockFlower) bool {
    return false;
}

/// java: BlockFlower.getRenderType()I
pub fn getRenderType(_: *BlockFlower) i32 {
    return 1;
}
