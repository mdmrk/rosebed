const std = @import("std");

const java = @import("java");
const oop = java.oop;

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const PistonBlockTextures = @import("../util/PistonBlockTextures.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const BlockContainer = @import("BlockContainer.zig");
const Material = @import("Material.zig");
const TileEntityPiston = @import("TileEntityPiston.zig");

const TileEntity = IBlockAccess.TileEntity;

const BlockPistonMoving = @This();

pub const Base = BlockContainer;

base: BlockContainer,

/// java: BlockPistonMoving.<init>(I)V
pub fn init(self: *BlockPistonMoving, kind: Block.Kind, id: i32) void {
    self.base.init(kind, id, Material.field_31067_B);
    _ = self.base.base.setHardness(-1.0);
}

/// java: BlockPistonMoving.getBlockEntity()LTileEntity;
pub fn getBlockEntity(_: *BlockPistonMoving) ?*TileEntity {
    return null;
}

/// java: BlockPistonMoving.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(_: *BlockPistonMoving, _: *World, _: i32, _: i32, _: i32) void {}

/// java: BlockPistonMoving.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(self: *BlockPistonMoving, world: *World, x: i32, y: i32, z: i32) void {
    const tile = world.getBlockTileEntity(x, y, z);
    if (tile != null and oop.instanceOf(TileEntityPiston, tile.?)) {
        oop.cast(TileEntityPiston, tile.?).func_31011_l();
    } else {
        oop.super(BlockPistonMoving, "onBlockRemoval", self, .{ world, x, y, z });
    }
}

/// java: BlockPistonMoving.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(_: *BlockPistonMoving, _: *World, _: i32, _: i32, _: i32) bool {
    return false;
}

/// java: BlockPistonMoving.canPlaceBlockOnSide(LWorld;IIII)Z
pub fn canPlaceBlockOnSide(_: *BlockPistonMoving, _: *World, _: i32, _: i32, _: i32, _: i32) bool {
    return false;
}

/// java: BlockPistonMoving.getRenderType()I
pub fn getRenderType(_: *BlockPistonMoving) i32 {
    return -1;
}

/// java: BlockPistonMoving.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockPistonMoving) bool {
    return false;
}

/// java: BlockPistonMoving.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockPistonMoving) bool {
    return false;
}

/// java: BlockPistonMoving.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(_: *BlockPistonMoving, world: *World, x: i32, y: i32, z: i32, _: *EntityPlayer) bool {
    if (!world.isMultiplayerWorld() and world.getBlockTileEntity(x, y, z) == null) {
        _ = world.setBlockWithNotify(x, y, z, 0);
        return true;
    } else {
        return false;
    }
}

/// java: BlockPistonMoving.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockPistonMoving, _: i32, _: *java.Random) i32 {
    return 0;
}

/// java: BlockPistonMoving.dropBlockAsItemWithChance(LWorld;IIIIF)V
pub fn dropBlockAsItemWithChance(self: *BlockPistonMoving, world: *World, x: i32, y: i32, z: i32, _: i32, _: f32) void {
    if (!world.isMultiplayerWorld()) {
        const piston = self.getTileEntityPiston(world.blockAccess(), x, y, z);
        if (piston != null) {
            Block.blocksList[@intCast(piston.?.getStoredBlockID())].?.dropBlockAsItem(world, x, y, z, piston.?.getBlockMetadata());
        }
    }
}

/// java: BlockPistonMoving.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(_: *BlockPistonMoving, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    if (!world.isMultiplayerWorld() and world.getBlockTileEntity(x, y, z) == null) {}
}

/// java: BlockPistonMoving.func_31036_a(IIIZZ)LTileEntity;
pub fn newTileEntity(stored_block_id: i32, stored_metadata: i32, facing: i32, extending: bool, field_31023_j: bool) ?*TileEntity {
    const piston = std.heap.smp_allocator.create(TileEntityPiston) catch @panic("OOM");
    piston.* = .initExtended(stored_block_id, stored_metadata, facing, extending, field_31023_j);
    return &piston.base;
}

/// java: BlockPistonMoving.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(self: *BlockPistonMoving, world: *World, x: i32, y: i32, z: i32) ?*AxisAlignedBB {
    const piston = self.getTileEntityPiston(world.blockAccess(), x, y, z);
    if (piston == null) {
        return null;
    } else {
        var progress = piston.?.func_31008_a(0.0);
        if (piston.?.func_31015_b()) {
            progress = 1.0 - progress;
        }

        return self.func_31035_a(world, x, y, z, piston.?.getStoredBlockID(), progress, piston.?.func_31009_d());
    }
}

/// java: BlockPistonMoving.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(self: *BlockPistonMoving, access: IBlockAccess, x: i32, y: i32, z: i32) void {
    const piston = self.getTileEntityPiston(access, x, y, z);
    if (piston != null) {
        const stored = Block.blocksList[@intCast(piston.?.getStoredBlockID())];
        if (stored == null or stored.? == &self.base.base) {
            return;
        }

        const block = stored.?;
        oop.virtual(Block, "setBlockBoundsBasedOnState", block, .{ access, x, y, z });
        var progress = piston.?.func_31008_a(0.0);
        if (piston.?.func_31015_b()) {
            progress = 1.0 - progress;
        }

        const facing: usize = @intCast(piston.?.func_31009_d());
        self.base.base.min_x = block.min_x - offset(PistonBlockTextures.field_31056_b[facing], progress);
        self.base.base.min_y = block.min_y - offset(PistonBlockTextures.field_31059_c[facing], progress);
        self.base.base.min_z = block.min_z - offset(PistonBlockTextures.field_31058_d[facing], progress);
        self.base.base.max_x = block.max_x - offset(PistonBlockTextures.field_31056_b[facing], progress);
        self.base.base.max_y = block.max_y - offset(PistonBlockTextures.field_31059_c[facing], progress);
        self.base.base.max_z = block.max_z - offset(PistonBlockTextures.field_31058_d[facing], progress);
    }
}

/// java: BlockPistonMoving.func_31035_a(LWorld;IIIIFI)LAxisAlignedBB;
pub fn func_31035_a(self: *BlockPistonMoving, world: *World, x: i32, y: i32, z: i32, block_id: i32, progress: f32, facing: i32) ?*AxisAlignedBB {
    if (block_id != 0 and block_id != self.base.base.block_id) {
        const result = oop.virtual(Block, "getCollisionBoundingBoxFromPool", Block.blocksList[@intCast(block_id)].?, .{ world, x, y, z });
        if (result == null) {
            return null;
        } else {
            const box = result.?;
            const f: usize = @intCast(facing);
            box.min_x -= offset(PistonBlockTextures.field_31056_b[f], progress);
            box.max_x -= offset(PistonBlockTextures.field_31056_b[f], progress);
            box.min_y -= offset(PistonBlockTextures.field_31059_c[f], progress);
            box.max_y -= offset(PistonBlockTextures.field_31059_c[f], progress);
            box.min_z -= offset(PistonBlockTextures.field_31058_d[f], progress);
            box.max_z -= offset(PistonBlockTextures.field_31058_d[f], progress);
            return box;
        }
    } else {
        return null;
    }
}

// The product is rounded to float before Java widens it.
fn offset(direction: i32, progress: f32) f64 {
    return @as(f32, @floatFromInt(direction)) * progress;
}

/// java: BlockPistonMoving.func_31034_c(LIBlockAccess;III)LTileEntityPiston;
fn getTileEntityPiston(_: *BlockPistonMoving, access: IBlockAccess, x: i32, y: i32, z: i32) ?*TileEntityPiston {
    const tile = access.getBlockTileEntity(x, y, z);
    return if (tile != null and oop.instanceOf(TileEntityPiston, tile.?)) oop.cast(TileEntityPiston, tile.?) else null;
}
