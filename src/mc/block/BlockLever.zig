const java = @import("java");
const oop = java.oop;

const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockLever = @This();

pub const Base = Block;

base: Block,

/// java: BlockLever.<init>(II)V
pub fn init(self: *BlockLever, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.circuits);
}

/// java: BlockLever.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockLever, _: *World, _: i32, _: i32, _: i32) ?*AxisAlignedBB {
    return null;
}

/// java: BlockLever.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockLever) bool {
    return false;
}

/// java: BlockLever.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockLever) bool {
    return false;
}

/// java: BlockLever.getRenderType()I
pub fn getRenderType(_: *BlockLever) i32 {
    return 12;
}

/// java: BlockLever.canPlaceBlockOnSide(LWorld;IIII)Z
pub fn canPlaceBlockOnSide(_: *BlockLever, world: *World, x: i32, y: i32, z: i32, side: i32) bool {
    if (side == 1) return world.isBlockNormalCube(x, y - 1, z);
    if (side == 2) return world.isBlockNormalCube(x, y, z + 1);
    if (side == 3) return world.isBlockNormalCube(x, y, z - 1);
    if (side == 4) return world.isBlockNormalCube(x + 1, y, z);
    if (side == 5) return world.isBlockNormalCube(x - 1, y, z);
    return false;
}

/// java: BlockLever.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(_: *BlockLever, world: *World, x: i32, y: i32, z: i32) bool {
    if (world.isBlockNormalCube(x - 1, y, z)) return true;
    if (world.isBlockNormalCube(x + 1, y, z)) return true;
    if (world.isBlockNormalCube(x, y, z - 1)) return true;
    if (world.isBlockNormalCube(x, y, z + 1)) return true;
    if (world.isBlockNormalCube(x, y - 1, z)) return true;
    return false;
}

/// java: BlockLever.onBlockPlaced(LWorld;IIII)V
pub fn onBlockPlaced(self: *BlockLever, world: *World, x: i32, y: i32, z: i32, side: i32) void {
    var meta = world.getBlockMetadata(x, y, z);
    const powered_bit = meta & 8;
    meta &= 7;
    var direction: i32 = -1;

    if (side == 1 and world.isBlockNormalCube(x, y - 1, z)) {
        direction = 5 + world.rand.nextIntBound(2);
    }
    if (side == 2 and world.isBlockNormalCube(x, y, z + 1)) {
        direction = 4;
    }
    if (side == 3 and world.isBlockNormalCube(x, y, z - 1)) {
        direction = 3;
    }
    if (side == 4 and world.isBlockNormalCube(x + 1, y, z)) {
        direction = 2;
    }
    if (side == 5 and world.isBlockNormalCube(x - 1, y, z)) {
        direction = 1;
    }

    if (direction == -1) {
        self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
        _ = world.setBlockWithNotify(x, y, z, 0);
    } else {
        world.setBlockMetadataWithNotify(x, y, z, direction + powered_bit);
    }
}

/// java: BlockLever.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockLever, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    if (self.checkIfAttachedToBlock(world, x, y, z)) {
        const meta = world.getBlockMetadata(x, y, z) & 7;
        var should_break = false;

        if (!world.isBlockNormalCube(x - 1, y, z) and meta == 1) should_break = true;
        if (!world.isBlockNormalCube(x + 1, y, z) and meta == 2) should_break = true;
        if (!world.isBlockNormalCube(x, y, z - 1) and meta == 3) should_break = true;
        if (!world.isBlockNormalCube(x, y, z + 1) and meta == 4) should_break = true;
        if (!world.isBlockNormalCube(x, y - 1, z) and meta == 5) should_break = true;
        if (!world.isBlockNormalCube(x, y - 1, z) and meta == 6) should_break = true;

        if (should_break) {
            self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
            _ = world.setBlockWithNotify(x, y, z, 0);
        }
    }
}

/// java: BlockLever.checkIfAttachedToBlock(LWorld;III)Z
fn checkIfAttachedToBlock(self: *BlockLever, world: *World, x: i32, y: i32, z: i32) bool {
    if (!oop.virtual(BlockLever, "canPlaceBlockAt", self, .{ world, x, y, z })) {
        self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
        _ = world.setBlockWithNotify(x, y, z, 0);
        return false;
    }
    return true;
}

/// java: BlockLever.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(self: *BlockLever, access: IBlockAccess, x: i32, y: i32, z: i32) void {
    const meta = access.getBlockMetadata(x, y, z) & 7;
    var width: f32 = 3.0 / 16.0;

    if (meta == 1) {
        self.base.setBlockBounds(0.0, 0.2, 0.5 - width, width * 2.0, 0.8, 0.5 + width);
    } else if (meta == 2) {
        self.base.setBlockBounds(1.0 - width * 2.0, 0.2, 0.5 - width, 1.0, 0.8, 0.5 + width);
    } else if (meta == 3) {
        self.base.setBlockBounds(0.5 - width, 0.2, 0.0, 0.5 + width, 0.8, width * 2.0);
    } else if (meta == 4) {
        self.base.setBlockBounds(0.5 - width, 0.2, 1.0 - width * 2.0, 0.5 + width, 0.8, 1.0);
    } else {
        width = 0.25;
        self.base.setBlockBounds(0.5 - width, 0.0, 0.5 - width, 0.5 + width, 0.6, 0.5 + width);
    }
}

/// java: BlockLever.onBlockClicked(LWorld;IIILEntityPlayer;)V
pub fn onBlockClicked(self: *BlockLever, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) void {
    _ = oop.virtual(BlockLever, "blockActivated", self, .{ world, x, y, z, player });
}

/// java: BlockLever.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(self: *BlockLever, world: *World, x: i32, y: i32, z: i32, _: *EntityPlayer) bool {
    if (world.isMultiplayerWorld()) {
        return true;
    }

    const meta = world.getBlockMetadata(x, y, z);
    const base_meta = meta & 7;
    const toggle = 8 - (meta & 8);

    world.setBlockMetadataWithNotify(x, y, z, base_meta + toggle);
    world.markBlocksDirty(x, y, z, x, y, z);

    const pitch: f32 = if (toggle > 0) 0.6 else 0.5;
    world.playSoundEffect(
        @as(f64, @floatFromInt(x)) + 0.5,
        @as(f64, @floatFromInt(y)) + 0.5,
        @as(f64, @floatFromInt(z)) + 0.5,
        "random.click",
        0.3,
        pitch,
    );

    world.notifyBlocksOfNeighborChange(x, y, z, self.base.block_id);

    if (base_meta == 1) {
        world.notifyBlocksOfNeighborChange(x - 1, y, z, self.base.block_id);
    } else if (base_meta == 2) {
        world.notifyBlocksOfNeighborChange(x + 1, y, z, self.base.block_id);
    } else if (base_meta == 3) {
        world.notifyBlocksOfNeighborChange(x, y, z - 1, self.base.block_id);
    } else if (base_meta == 4) {
        world.notifyBlocksOfNeighborChange(x, y, z + 1, self.base.block_id);
    } else {
        world.notifyBlocksOfNeighborChange(x, y - 1, z, self.base.block_id);
    }

    return true;
}

/// java: BlockLever.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(self: *BlockLever, world: *World, x: i32, y: i32, z: i32) void {
    const meta = world.getBlockMetadata(x, y, z);
    if ((meta & 8) > 0) {
        world.notifyBlocksOfNeighborChange(x, y, z, self.base.block_id);
        const base_meta = meta & 7;
        if (base_meta == 1) {
            world.notifyBlocksOfNeighborChange(x - 1, y, z, self.base.block_id);
        } else if (base_meta == 2) {
            world.notifyBlocksOfNeighborChange(x + 1, y, z, self.base.block_id);
        } else if (base_meta == 3) {
            world.notifyBlocksOfNeighborChange(x, y, z - 1, self.base.block_id);
        } else if (base_meta == 4) {
            world.notifyBlocksOfNeighborChange(x, y, z + 1, self.base.block_id);
        } else {
            world.notifyBlocksOfNeighborChange(x, y - 1, z, self.base.block_id);
        }
    }
    oop.super(BlockLever, "onBlockRemoval", self, .{ world, x, y, z });
}

/// java: BlockLever.isPoweringTo(LIBlockAccess;IIII)Z
pub fn isPoweringTo(_: *BlockLever, access: IBlockAccess, x: i32, y: i32, z: i32, _: i32) bool {
    return (access.getBlockMetadata(x, y, z) & 8) > 0;
}

/// java: BlockLever.isIndirectlyPoweringTo(LWorld;IIII)Z
pub fn isIndirectlyPoweringTo(_: *BlockLever, world: *World, x: i32, y: i32, z: i32, side: i32) bool {
    const meta = world.getBlockMetadata(x, y, z);
    if ((meta & 8) == 0) return false;

    const base_meta = meta & 7;
    if (base_meta == 6 and side == 1) return true;
    if (base_meta == 5 and side == 1) return true;
    if (base_meta == 4 and side == 2) return true;
    if (base_meta == 3 and side == 3) return true;
    if (base_meta == 2 and side == 4) return true;
    if (base_meta == 1 and side == 5) return true;
    return false;
}

/// java: BlockLever.canProvidePower()Z
pub fn canProvidePower(_: *BlockLever) bool {
    return true;
}
