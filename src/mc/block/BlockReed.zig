const java = @import("java");
const oop = java.oop;

const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Items = @import("../item/Items.zig");
const Material = @import("Material.zig");
const World = @import("../world/World.zig");

const BlockReed = @This();

pub const Base = Block;

base: Block,

/// java: BlockReed.<init>(II)V
pub fn init(self: *BlockReed, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.init(kind, id, Material.plants);
    self.base.block_index_in_texture = texture;
    const inset: f32 = 6.0 / 16.0;
    self.base.setBlockBounds(0.5 - inset, 0.0, 0.5 - inset, 0.5 + inset, 1.0, 0.5 + inset);
    _ = self.base.setTickOnLoad(true);
}

/// java: BlockReed.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockReed, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    if (world.isAirBlock(x, y + 1, z)) {
        var height: i32 = 1;
        while (world.getBlockId(x, y - height, z) == self.base.block_id) : (height += 1) {}

        if (height < 3) {
            const meta = world.getBlockMetadata(x, y, z);
            if (meta == 15) {
                _ = world.setBlockWithNotify(x, y + 1, z, self.base.block_id);
                world.setBlockMetadataWithNotify(x, y, z, 0);
            } else {
                world.setBlockMetadataWithNotify(x, y, z, meta + 1);
            }
        }
    }
}

/// java: BlockReed.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(self: *BlockReed, world: *World, x: i32, y: i32, z: i32) bool {
    const below = world.getBlockId(x, y - 1, z);
    if (below == self.base.block_id) return true;
    if (below != Blocks.id.grass and below != Blocks.id.dirt) return false;
    if (world.getBlockMaterial(x - 1, y - 1, z) == Material.water) return true;
    if (world.getBlockMaterial(x + 1, y - 1, z) == Material.water) return true;
    if (world.getBlockMaterial(x, y - 1, z - 1) == Material.water) return true;
    return world.getBlockMaterial(x, y - 1, z + 1) == Material.water;
}

/// java: BlockReed.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockReed, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    self.checkBlockCoordValid(world, x, y, z);
}

/// java: BlockReed.checkBlockCoordValid(LWorld;III)V
fn checkBlockCoordValid(self: *BlockReed, world: *World, x: i32, y: i32, z: i32) void {
    if (!oop.virtual(BlockReed, "canBlockStay", self, .{ world, x, y, z })) {
        self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
        _ = world.setBlockWithNotify(x, y, z, 0);
    }
}

/// java: BlockReed.canBlockStay(LWorld;III)Z
pub fn canBlockStay(self: *BlockReed, world: *World, x: i32, y: i32, z: i32) bool {
    return oop.virtual(BlockReed, "canPlaceBlockAt", self, .{ world, x, y, z });
}

/// java: BlockReed.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockReed, _: *World, _: i32, _: i32, _: i32) ?*AxisAlignedBB {
    return null;
}

/// java: BlockReed.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockReed, _: i32, _: *java.Random) i32 {
    return Items.id.reed;
}

/// java: BlockReed.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockReed) bool {
    return false;
}

/// java: BlockReed.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockReed) bool {
    return false;
}

/// java: BlockReed.getRenderType()I
pub fn getRenderType(_: *BlockReed) i32 {
    return 1;
}
