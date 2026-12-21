const java = @import("java");
const oop = java.oop;

const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockButton = @This();

pub const Base = Block;

base: Block,

/// java: BlockButton.<init>(II)V
pub fn init(self: *BlockButton, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.circuits);
    _ = self.base.setTickOnLoad(true);
}

/// java: BlockButton.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockButton, _: *World, _: i32, _: i32, _: i32) ?*AxisAlignedBB {
    return null;
}

/// java: BlockButton.tickRate()I
pub fn tickRate(_: *BlockButton) i32 {
    return 20;
}

/// java: BlockButton.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockButton) bool {
    return false;
}

/// java: BlockButton.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockButton) bool {
    return false;
}

/// java: BlockButton.canPlaceBlockOnSide(LWorld;IIII)Z
pub fn canPlaceBlockOnSide(_: *BlockButton, world: *World, x: i32, y: i32, z: i32, side: i32) bool {
    if (side == 2) return world.isBlockNormalCube(x, y, z + 1);
    if (side == 3) return world.isBlockNormalCube(x, y, z - 1);
    if (side == 4) return world.isBlockNormalCube(x + 1, y, z);
    if (side == 5) return world.isBlockNormalCube(x - 1, y, z);
    return false;
}

/// java: BlockButton.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(_: *BlockButton, world: *World, x: i32, y: i32, z: i32) bool {
    return world.isBlockNormalCube(x - 1, y, z) or
        world.isBlockNormalCube(x + 1, y, z) or
        world.isBlockNormalCube(x, y, z - 1) or
        world.isBlockNormalCube(x, y, z + 1);
}

/// java: BlockButton.onBlockPlaced(LWorld;IIII)V
pub fn onBlockPlaced(self: *BlockButton, world: *World, x: i32, y: i32, z: i32, side: i32) void {
    var meta = world.getBlockMetadata(x, y, z);
    const powered_bit = meta & 8;
    meta &= 7;

    if (side == 2 and world.isBlockNormalCube(x, y, z + 1)) {
        meta = 4;
    } else if (side == 3 and world.isBlockNormalCube(x, y, z - 1)) {
        meta = 3;
    } else if (side == 4 and world.isBlockNormalCube(x + 1, y, z)) {
        meta = 2;
    } else if (side == 5 and world.isBlockNormalCube(x - 1, y, z)) {
        meta = 1;
    } else {
        meta = self.getOrientation(world, x, y, z);
    }

    world.setBlockMetadataWithNotify(x, y, z, meta + powered_bit);
}

/// java: BlockButton.getOrientation(LWorld;III)I
fn getOrientation(_: *BlockButton, world: *World, x: i32, y: i32, z: i32) i32 {
    if (world.isBlockNormalCube(x - 1, y, z)) return 1;
    if (world.isBlockNormalCube(x + 1, y, z)) return 2;
    if (world.isBlockNormalCube(x, y, z - 1)) return 3;
    if (world.isBlockNormalCube(x, y, z + 1)) return 4;
    return 1;
}

/// java: BlockButton.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockButton, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    if (self.func_305_h(world, x, y, z)) {
        const meta = world.getBlockMetadata(x, y, z) & 7;
        var should_break = false;

        if (!world.isBlockNormalCube(x - 1, y, z) and meta == 1) {
            should_break = true;
        }
        if (!world.isBlockNormalCube(x + 1, y, z) and meta == 2) {
            should_break = true;
        }
        if (!world.isBlockNormalCube(x, y, z - 1) and meta == 3) {
            should_break = true;
        }
        if (!world.isBlockNormalCube(x, y, z + 1) and meta == 4) {
            should_break = true;
        }

        if (should_break) {
            self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
            _ = world.setBlockWithNotify(x, y, z, 0);
        }
    }
}

/// java: BlockButton.func_305_h(LWorld;III)Z
fn func_305_h(self: *BlockButton, world: *World, x: i32, y: i32, z: i32) bool {
    if (!oop.virtual(BlockButton, "canPlaceBlockAt", self, .{ world, x, y, z })) {
        self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
        _ = world.setBlockWithNotify(x, y, z, 0);
        return false;
    }
    return true;
}

/// java: BlockButton.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(self: *BlockButton, access: IBlockAccess, x: i32, y: i32, z: i32) void {
    const meta = access.getBlockMetadata(x, y, z);
    const orientation = meta & 7;
    const powered = (meta & 8) > 0;

    const var8: f32 = 6.0 / 16.0;
    const var9: f32 = 10.0 / 16.0;
    const var10: f32 = 3.0 / 16.0;
    var var11: f32 = 2.0 / 16.0;

    if (powered) {
        var11 = 1.0 / 16.0;
    }

    if (orientation == 1) {
        self.base.setBlockBounds(0.0, var8, 0.5 - var10, var11, var9, 0.5 + var10);
    } else if (orientation == 2) {
        self.base.setBlockBounds(1.0 - var11, var8, 0.5 - var10, 1.0, var9, 0.5 + var10);
    } else if (orientation == 3) {
        self.base.setBlockBounds(0.5 - var10, var8, 0.0, 0.5 + var10, var9, var11);
    } else if (orientation == 4) {
        self.base.setBlockBounds(0.5 - var10, var8, 1.0 - var11, 0.5 + var10, var9, 1.0);
    }
}

/// java: BlockButton.onBlockClicked(LWorld;IIILEntityPlayer;)V
pub fn onBlockClicked(self: *BlockButton, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) void {
    _ = oop.virtual(BlockButton, "blockActivated", self, .{ world, x, y, z, player });
}

/// java: BlockButton.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(self: *BlockButton, world: *World, x: i32, y: i32, z: i32, _: *EntityPlayer) bool {
    const meta = world.getBlockMetadata(x, y, z);
    const orientation = meta & 7;
    const remaining: i32 = 8 - (meta & 8);

    if (remaining == 0) return true;

    world.setBlockMetadataWithNotify(x, y, z, orientation + remaining);
    world.markBlocksDirty(x, y, z, x, y, z);
    world.playSoundEffect(
        @as(f64, @floatFromInt(x)) + 0.5,
        @as(f64, @floatFromInt(y)) + 0.5,
        @as(f64, @floatFromInt(z)) + 0.5,
        "random.click",
        0.3,
        0.6,
    );
    world.notifyBlocksOfNeighborChange(x, y, z, self.base.block_id);

    if (orientation == 1) {
        world.notifyBlocksOfNeighborChange(x - 1, y, z, self.base.block_id);
    } else if (orientation == 2) {
        world.notifyBlocksOfNeighborChange(x + 1, y, z, self.base.block_id);
    } else if (orientation == 3) {
        world.notifyBlocksOfNeighborChange(x, y, z - 1, self.base.block_id);
    } else if (orientation == 4) {
        world.notifyBlocksOfNeighborChange(x, y, z + 1, self.base.block_id);
    } else {
        world.notifyBlocksOfNeighborChange(x, y - 1, z, self.base.block_id);
    }

    world.scheduleBlockUpdate(x, y, z, self.base.block_id, self.tickRate());
    return true;
}

/// java: BlockButton.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(self: *BlockButton, world: *World, x: i32, y: i32, z: i32) void {
    const meta = world.getBlockMetadata(x, y, z);
    if ((meta & 8) > 0) {
        world.notifyBlocksOfNeighborChange(x, y, z, self.base.block_id);
        const orientation = meta & 7;
        if (orientation == 1) {
            world.notifyBlocksOfNeighborChange(x - 1, y, z, self.base.block_id);
        } else if (orientation == 2) {
            world.notifyBlocksOfNeighborChange(x + 1, y, z, self.base.block_id);
        } else if (orientation == 3) {
            world.notifyBlocksOfNeighborChange(x, y, z - 1, self.base.block_id);
        } else if (orientation == 4) {
            world.notifyBlocksOfNeighborChange(x, y, z + 1, self.base.block_id);
        } else {
            world.notifyBlocksOfNeighborChange(x, y - 1, z, self.base.block_id);
        }
    }
    oop.super(BlockButton, "onBlockRemoval", self, .{ world, x, y, z });
}

/// java: BlockButton.isPoweringTo(LIBlockAccess;IIII)Z
pub fn isPoweringTo(_: *BlockButton, access: IBlockAccess, x: i32, y: i32, z: i32, _: i32) bool {
    return (access.getBlockMetadata(x, y, z) & 8) > 0;
}

/// java: BlockButton.isIndirectlyPoweringTo(LWorld;IIII)Z
pub fn isIndirectlyPoweringTo(_: *BlockButton, world: *World, x: i32, y: i32, z: i32, side: i32) bool {
    const meta = world.getBlockMetadata(x, y, z);
    if ((meta & 8) == 0) return false;
    const orientation = meta & 7;
    return (orientation == 5 and side == 1) or
        (orientation == 4 and side == 2) or
        (orientation == 3 and side == 3) or
        (orientation == 2 and side == 4) or
        (orientation == 1 and side == 5);
}

/// java: BlockButton.canProvidePower()Z
pub fn canProvidePower(_: *BlockButton) bool {
    return true;
}

/// java: BlockButton.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockButton, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    if (!world.isMultiplayerWorld()) {
        const meta = world.getBlockMetadata(x, y, z);
        if ((meta & 8) != 0) {
            world.setBlockMetadataWithNotify(x, y, z, meta & 7);
            world.notifyBlocksOfNeighborChange(x, y, z, self.base.block_id);
            const orientation = meta & 7;
            if (orientation == 1) {
                world.notifyBlocksOfNeighborChange(x - 1, y, z, self.base.block_id);
            } else if (orientation == 2) {
                world.notifyBlocksOfNeighborChange(x + 1, y, z, self.base.block_id);
            } else if (orientation == 3) {
                world.notifyBlocksOfNeighborChange(x, y, z - 1, self.base.block_id);
            } else if (orientation == 4) {
                world.notifyBlocksOfNeighborChange(x, y, z + 1, self.base.block_id);
            } else {
                world.notifyBlocksOfNeighborChange(x, y - 1, z, self.base.block_id);
            }
            world.playSoundEffect(
                @as(f64, @floatFromInt(x)) + 0.5,
                @as(f64, @floatFromInt(y)) + 0.5,
                @as(f64, @floatFromInt(z)) + 0.5,
                "random.click",
                0.3,
                0.5,
            );
            world.markBlocksDirty(x, y, z, x, y, z);
        }
    }
}

/// java: BlockButton.setBlockBoundsForItemRender()V
pub fn setBlockBoundsForItemRender(self: *BlockButton) void {
    const var1: f32 = 3.0 / 16.0;
    const var2: f32 = 2.0 / 16.0;
    const var3: f32 = 2.0 / 16.0;
    self.base.setBlockBounds(
        0.5 - var1,
        0.5 - var2,
        0.5 - var3,
        0.5 + var1,
        0.5 + var2,
        0.5 + var3,
    );
}
