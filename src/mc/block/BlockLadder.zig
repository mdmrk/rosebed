const java = @import("java");
const oop = java.oop;

const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockLadder = @This();

pub const Base = Block;

base: Block,

/// java: BlockLadder.<init>(II)V
pub fn init(self: *BlockLadder, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.circuits);
}

/// java: BlockLadder.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(self: *BlockLadder, world: *World, x: i32, y: i32, z: i32) ?*AxisAlignedBB {
    const meta = world.getBlockMetadata(x, y, z);
    const inset: f32 = 2.0 / 16.0;
    if (meta == 2) {
        self.base.setBlockBounds(0.0, 0.0, 1.0 - inset, 1.0, 1.0, 1.0);
    }
    if (meta == 3) {
        self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, inset);
    }
    if (meta == 4) {
        self.base.setBlockBounds(1.0 - inset, 0.0, 0.0, 1.0, 1.0, 1.0);
    }
    if (meta == 5) {
        self.base.setBlockBounds(0.0, 0.0, 0.0, inset, 1.0, 1.0);
    }
    return oop.super(BlockLadder, "getCollisionBoundingBoxFromPool", self, .{ world, x, y, z });
}

/// java: BlockLadder.getSelectedBoundingBoxFromPool(LWorld;III)LAxisAlignedBB; (client only)
pub fn getSelectedBoundingBoxFromPool(self: *BlockLadder, world: *World, x: i32, y: i32, z: i32) *AxisAlignedBB {
    const meta = world.getBlockMetadata(x, y, z);
    const inset: f32 = 2.0 / 16.0;
    if (meta == 2) {
        self.base.setBlockBounds(0.0, 0.0, 1.0 - inset, 1.0, 1.0, 1.0);
    }
    if (meta == 3) {
        self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, inset);
    }
    if (meta == 4) {
        self.base.setBlockBounds(1.0 - inset, 0.0, 0.0, 1.0, 1.0, 1.0);
    }
    if (meta == 5) {
        self.base.setBlockBounds(0.0, 0.0, 0.0, inset, 1.0, 1.0);
    }
    return oop.super(BlockLadder, "getSelectedBoundingBoxFromPool", self, .{ world, x, y, z });
}

/// java: BlockLadder.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockLadder) bool {
    return false;
}

/// java: BlockLadder.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockLadder) bool {
    return false;
}

/// java: BlockLadder.getRenderType()I (client only)
pub fn getRenderType(_: *BlockLadder) i32 {
    return 8;
}

/// java: BlockLadder.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(_: *BlockLadder, world: *World, x: i32, y: i32, z: i32) bool {
    if (world.isBlockNormalCube(x - 1, y, z)) return true;
    if (world.isBlockNormalCube(x + 1, y, z)) return true;
    if (world.isBlockNormalCube(x, y, z - 1)) return true;
    return world.isBlockNormalCube(x, y, z + 1);
}

/// java: BlockLadder.onBlockPlaced(LWorld;IIII)V
pub fn onBlockPlaced(_: *BlockLadder, world: *World, x: i32, y: i32, z: i32, side: i32) void {
    var meta = world.getBlockMetadata(x, y, z);
    if ((meta == 0 or side == 2) and world.isBlockNormalCube(x, y, z + 1)) {
        meta = 2;
    }
    if ((meta == 0 or side == 3) and world.isBlockNormalCube(x, y, z - 1)) {
        meta = 3;
    }
    if ((meta == 0 or side == 4) and world.isBlockNormalCube(x + 1, y, z)) {
        meta = 4;
    }
    if ((meta == 0 or side == 5) and world.isBlockNormalCube(x - 1, y, z)) {
        meta = 5;
    }
    world.setBlockMetadataWithNotify(x, y, z, meta);
}

/// java: BlockLadder.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockLadder, world: *World, x: i32, y: i32, z: i32, neighbor_id: i32) void {
    const meta = world.getBlockMetadata(x, y, z);
    var can_stay = false;
    if (meta == 2 and world.isBlockNormalCube(x, y, z + 1)) {
        can_stay = true;
    }
    if (meta == 3 and world.isBlockNormalCube(x, y, z - 1)) {
        can_stay = true;
    }
    if (meta == 4 and world.isBlockNormalCube(x + 1, y, z)) {
        can_stay = true;
    }
    if (meta == 5 and world.isBlockNormalCube(x - 1, y, z)) {
        can_stay = true;
    }
    if (!can_stay) {
        self.base.dropBlockAsItem(world, x, y, z, meta);
        _ = world.setBlockWithNotify(x, y, z, 0);
    }
    oop.super(BlockLadder, "onNeighborBlockChange", self, .{ world, x, y, z, neighbor_id });
}

/// java: BlockLadder.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockLadder, _: *java.Random) i32 {
    return 1;
}
