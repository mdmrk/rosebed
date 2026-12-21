const java = @import("java");
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockFarmland = @This();

pub const Base = Block;

base: Block,

/// java: BlockFarmland.<init>(I)V
pub fn init(self: *BlockFarmland, kind: Block.Kind, id: i32) void {
    self.base.init(kind, id, Material.ground);
    self.base.block_index_in_texture = 87;
    _ = self.base.setTickOnLoad(true);
    self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 15.0 / 16.0, 1.0);
    _ = self.base.setLightOpacity(255);
}

/// java: BlockFarmland.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockFarmland, _: *World, x: i32, y: i32, z: i32) ?*AxisAlignedBB {
    return AxisAlignedBB.getBoundingBoxFromPool(
        @floatFromInt(x + 0),
        @floatFromInt(y + 0),
        @floatFromInt(z + 0),
        @floatFromInt(x + 1),
        @floatFromInt(y + 1),
        @floatFromInt(z + 1),
    );
}

/// java: BlockFarmland.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockFarmland) bool {
    return false;
}

/// java: BlockFarmland.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockFarmland) bool {
    return false;
}

/// java: BlockFarmland.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockFarmland, face: i32, meta: i32) i32 {
    if (face == 1 and meta > 0) return self.base.block_index_in_texture - 1;
    return if (face == 1) self.base.block_index_in_texture else 2;
}

/// java: BlockFarmland.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockFarmland, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    if (rand.nextIntBound(5) == 0) {
        if (!self.isWaterNearby(world, x, y, z) and !world.canBlockBeRainedOn(x, y + 1, z)) {
            const meta = world.getBlockMetadata(x, y, z);
            if (meta > 0) {
                world.setBlockMetadataWithNotify(x, y, z, meta - 1);
            } else if (!self.isCropsNearby(world, x, y, z)) {
                _ = world.setBlockWithNotify(x, y, z, Blocks.id.dirt);
            }
        } else {
            world.setBlockMetadataWithNotify(x, y, z, 7);
        }
    }
}

/// java: BlockFarmland.onEntityWalking(LWorld;IIILEntity;)V
pub fn onEntityWalking(_: *BlockFarmland, world: *World, x: i32, y: i32, z: i32, _: *Entity) void {
    if (world.rand.nextIntBound(4) == 0) {
        _ = world.setBlockWithNotify(x, y, z, Blocks.id.dirt);
    }
}

/// java: BlockFarmland.isCropsNearby(LWorld;III)Z
fn isCropsNearby(_: *BlockFarmland, world: *World, x: i32, y: i32, z: i32) bool {
    const radius: i8 = 0;
    var dx: i32 = x - radius;
    while (dx <= x + radius) : (dx += 1) {
        var dz: i32 = z - radius;
        while (dz <= z + radius) : (dz += 1) {
            if (world.getBlockId(dx, y + 1, dz) == Blocks.id.crops) {
                return true;
            }
        }
    }
    return false;
}

/// java: BlockFarmland.isWaterNearby(LWorld;III)Z
fn isWaterNearby(_: *BlockFarmland, world: *World, x: i32, y: i32, z: i32) bool {
    var dx: i32 = x - 4;
    while (dx <= x + 4) : (dx += 1) {
        var dy: i32 = y;
        while (dy <= y + 1) : (dy += 1) {
            var dz: i32 = z - 4;
            while (dz <= z + 4) : (dz += 1) {
                if (world.getBlockMaterial(dx, dy, dz) == Material.water) {
                    return true;
                }
            }
        }
    }
    return false;
}

/// java: BlockFarmland.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockFarmland, world: *World, x: i32, y: i32, z: i32, id: i32) void {
    _ = oop.super(BlockFarmland, "onNeighborBlockChange", self, .{ world, x, y, z, id });
    const above = world.getBlockMaterial(x, y + 1, z);
    if (oop.virtual(Material, "isSolid", above, .{})) {
        _ = world.setBlockWithNotify(x, y, z, Blocks.id.dirt);
    }
}

/// java: BlockFarmland.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockFarmland, _: i32, rand: *java.Random) i32 {
    const dirt = Block.blocksList[Blocks.id.dirt].?;
    return oop.virtual(Block, "idDropped", dirt, .{ 0, rand });
}
