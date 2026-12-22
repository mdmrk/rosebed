const java = @import("java");
const oop = java.oop;

const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const MovingObjectPosition = @import("../util/MovingObjectPosition.zig");
const Vec3D = @import("../util/Vec3D.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");
const RailLogic = @import("RailLogic.zig");

const BlockRail = @This();

pub const Base = Block;

base: Block,
is_powered: bool,

/// java: BlockRail.isRailBlockAt(LWorld;III)Z
pub fn isRailBlockAt(world: *World, x: i32, y: i32, z: i32) bool {
    const id = world.getBlockId(x, y, z);
    return id == Blocks.id.rail or id == Blocks.id.railPowered or id == Blocks.id.railDetector;
}

/// java: BlockRail.isRailBlock(I)Z
pub fn isRailBlock(id: i32) bool {
    return id == Blocks.id.rail or id == Blocks.id.railPowered or id == Blocks.id.railDetector;
}

/// java: BlockRail.<init>(IIZ)V
pub fn init(self: *BlockRail, kind: Block.Kind, id: i32, texture: i32, is_powered: bool) void {
    self.base.initWithTexture(kind, id, texture, Material.circuits);
    self.is_powered = is_powered;
    self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 2.0 / 16.0, 1.0);
}

/// java: BlockRail.getIsPowered()Z
pub fn getIsPowered(self: *BlockRail) bool {
    return self.is_powered;
}

/// java: BlockRail.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockRail, _: *World, _: i32, _: i32, _: i32) ?*AxisAlignedBB {
    return null;
}

/// java: BlockRail.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockRail) bool {
    return false;
}

/// java: BlockRail.collisionRayTrace(LWorld;IIILVec3D;LVec3D;)LMovingObjectPosition;
pub fn collisionRayTrace(self: *BlockRail, world: *World, x: i32, y: i32, z: i32, from: Vec3D, to: Vec3D) ?MovingObjectPosition {
    oop.virtual(BlockRail, "setBlockBoundsBasedOnState", self, .{ world.blockAccess(), x, y, z });
    return oop.super(BlockRail, "collisionRayTrace", self, .{ world, x, y, z, from, to });
}

/// java: BlockRail.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(self: *BlockRail, access: IBlockAccess, x: i32, y: i32, z: i32) void {
    const meta = access.getBlockMetadata(x, y, z);
    if (meta >= 2 and meta <= 5) {
        self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 10.0 / 16.0, 1.0);
    } else {
        self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 2.0 / 16.0, 1.0);
    }
}

/// java: BlockRail.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockRail, _: i32, meta: i32) i32 {
    if (self.is_powered) {
        if (self.base.block_id == Blocks.id.railPowered and (meta & 8) == 0) {
            return self.base.block_index_in_texture -% 16;
        }
    } else if (meta >= 6) {
        return self.base.block_index_in_texture -% 16;
    }

    return self.base.block_index_in_texture;
}

/// java: BlockRail.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockRail) bool {
    return false;
}

/// java: BlockRail.getRenderType()I (client only)
pub fn getRenderType(_: *BlockRail) i32 {
    return 9;
}

/// java: BlockRail.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockRail, _: *java.Random) i32 {
    return 1;
}

/// java: BlockRail.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(_: *BlockRail, world: *World, x: i32, y: i32, z: i32) bool {
    return world.isBlockNormalCube(x, y -% 1, z);
}

/// java: BlockRail.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockRail, world: *World, x: i32, y: i32, z: i32) void {
    if (!world.isMultiplayerWorld()) {
        self.updateTrackShape(world, x, y, z, true);
    }
}

/// java: BlockRail.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockRail, world: *World, x: i32, y: i32, z: i32, neighbor_id: i32) void {
    if (!world.isMultiplayerWorld()) {
        const meta = world.getBlockMetadata(x, y, z);
        var shape = meta;
        if (self.is_powered) {
            shape = meta & 7;
        }

        var unsupported = false;
        if (!world.isBlockNormalCube(x, y -% 1, z)) {
            unsupported = true;
        }

        if (shape == 2 and !world.isBlockNormalCube(x +% 1, y, z)) {
            unsupported = true;
        }

        if (shape == 3 and !world.isBlockNormalCube(x -% 1, y, z)) {
            unsupported = true;
        }

        if (shape == 4 and !world.isBlockNormalCube(x, y, z -% 1)) {
            unsupported = true;
        }

        if (shape == 5 and !world.isBlockNormalCube(x, y, z +% 1)) {
            unsupported = true;
        }

        if (unsupported) {
            self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
            _ = world.setBlockWithNotify(x, y, z, 0);
        } else if (self.base.block_id == Blocks.id.railPowered) {
            var powered = world.isBlockIndirectlyGettingPowered(x, y, z) or world.isBlockIndirectlyGettingPowered(x, y +% 1, z);
            powered = powered or self.isPoweredAlongTrack(world, x, y, z, meta, true, 0) or self.isPoweredAlongTrack(world, x, y, z, meta, false, 0);
            var changed = false;
            if (powered and (meta & 8) == 0) {
                world.setBlockMetadataWithNotify(x, y, z, shape | 8);
                changed = true;
            } else if (!powered and (meta & 8) != 0) {
                world.setBlockMetadataWithNotify(x, y, z, shape);
                changed = true;
            }

            if (changed) {
                world.notifyBlocksOfNeighborChange(x, y -% 1, z, self.base.block_id);
                if (shape == 2 or shape == 3 or shape == 4 or shape == 5) {
                    world.notifyBlocksOfNeighborChange(x, y +% 1, z, self.base.block_id);
                }
            }
        } else if (neighbor_id > 0 and oop.virtual(Block, "canProvidePower", Block.blocksList[@intCast(neighbor_id)].?, .{}) and !self.is_powered) {
            var logic = RailLogic.init(self, world, x, y, z);
            if (RailLogic.getNAdjacentTracks(&logic) == 3) {
                self.updateTrackShape(world, x, y, z, false);
            }
        }
    }
}

/// java: BlockRail.func_4031_h(LWorld;IIIZ)V
fn updateTrackShape(self: *BlockRail, world: *World, x: i32, y: i32, z: i32, force: bool) void {
    if (!world.isMultiplayerWorld()) {
        var logic = RailLogic.init(self, world, x, y, z);
        logic.updateShape(world.isBlockIndirectlyGettingPowered(x, y, z), force);
    }
}

/// java: BlockRail.func_27044_a(LWorld;IIIIZI)Z
fn isPoweredAlongTrack(self: *BlockRail, world: *World, x_in: i32, y_in: i32, z_in: i32, meta: i32, forward: bool, distance: i32) bool {
    if (distance >= 8) {
        return false;
    } else {
        var x = x_in;
        var y = y_in;
        var z = z_in;
        var shape = meta & 7;
        var check_below = true;
        switch (shape) {
            0 => {
                if (forward) {
                    z +%= 1;
                } else {
                    z -%= 1;
                }
            },
            1 => {
                if (forward) {
                    x -%= 1;
                } else {
                    x +%= 1;
                }
            },
            2 => {
                if (forward) {
                    x -%= 1;
                } else {
                    x +%= 1;
                    y +%= 1;
                    check_below = false;
                }

                shape = 1;
            },
            3 => {
                if (forward) {
                    x -%= 1;
                    y +%= 1;
                    check_below = false;
                } else {
                    x +%= 1;
                }

                shape = 1;
            },
            4 => {
                if (forward) {
                    z +%= 1;
                } else {
                    z -%= 1;
                    y +%= 1;
                    check_below = false;
                }

                shape = 0;
            },
            5 => {
                if (forward) {
                    z +%= 1;
                    y +%= 1;
                    check_below = false;
                } else {
                    z -%= 1;
                }

                shape = 0;
            },
            else => {},
        }

        return if (self.isPoweredRailAt(world, x, y, z, forward, distance, shape))
            true
        else
            check_below and self.isPoweredRailAt(world, x, y -% 1, z, forward, distance, shape);
    }
}

/// java: BlockRail.func_27043_a(LWorld;IIIZII)Z
fn isPoweredRailAt(self: *BlockRail, world: *World, x: i32, y: i32, z: i32, forward: bool, distance: i32, shape: i32) bool {
    const id = world.getBlockId(x, y, z);
    if (id == Blocks.id.railPowered) {
        const meta = world.getBlockMetadata(x, y, z);
        const other_shape = meta & 7;
        if (shape == 1 and (other_shape == 0 or other_shape == 4 or other_shape == 5)) {
            return false;
        }

        if (shape == 0 and (other_shape == 1 or other_shape == 2 or other_shape == 3)) {
            return false;
        }

        if ((meta & 8) != 0) {
            if (!world.isBlockIndirectlyGettingPowered(x, y, z) and !world.isBlockIndirectlyGettingPowered(x, y +% 1, z)) {
                return self.isPoweredAlongTrack(world, x, y, z, meta, forward, distance +% 1);
            }

            return true;
        }
    }

    return false;
}

/// java: BlockRail.getMobilityFlag()I
pub fn getMobilityFlag(_: *BlockRail) i32 {
    return 0;
}

/// java: BlockRail.isPoweredBlockRail(LBlockRail;)Z
pub fn isPoweredBlockRail(rail: *BlockRail) bool {
    return rail.is_powered;
}
