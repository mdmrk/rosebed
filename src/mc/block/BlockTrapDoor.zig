const java = @import("java");
const oop = java.oop;

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const MovingObjectPosition = @import("../util/MovingObjectPosition.zig");
const Vec3D = @import("../util/Vec3D.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockTrapDoor = @This();

pub const Base = Block;

base: Block,

/// java: BlockTrapDoor.<init>(ILMaterial;)V
pub fn init(self: *BlockTrapDoor, kind: Block.Kind, id: i32, material: *Material) void {
    self.base.init(kind, id, material);
    self.base.block_index_in_texture = 84;
    if (material == Material.iron) {
        self.base.block_index_in_texture += 1;
    }
    const half: f32 = 0.5;
    const top: f32 = 1.0;
    self.base.setBlockBounds(0.5 - half, 0.0, 0.5 - half, 0.5 + half, top, 0.5 + half);
}

/// java: BlockTrapDoor.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockTrapDoor) bool {
    return false;
}

/// java: BlockTrapDoor.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockTrapDoor) bool {
    return false;
}

/// java: BlockTrapDoor.getRenderType()I
pub fn getRenderType(_: *BlockTrapDoor) i32 {
    return 0;
}

/// java: BlockTrapDoor.getSelectedBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getSelectedBoundingBoxFromPool(self: *BlockTrapDoor, world: *World, x: i32, y: i32, z: i32) *AxisAlignedBB {
    oop.virtual(BlockTrapDoor, "setBlockBoundsBasedOnState", self, .{ world.blockAccess(), x, y, z });
    return oop.super(BlockTrapDoor, "getSelectedBoundingBoxFromPool", self, .{ world, x, y, z });
}

/// java: BlockTrapDoor.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(self: *BlockTrapDoor, world: *World, x: i32, y: i32, z: i32) ?*AxisAlignedBB {
    oop.virtual(BlockTrapDoor, "setBlockBoundsBasedOnState", self, .{ world.blockAccess(), x, y, z });
    return oop.super(BlockTrapDoor, "getCollisionBoundingBoxFromPool", self, .{ world, x, y, z });
}

/// java: BlockTrapDoor.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(self: *BlockTrapDoor, access: IBlockAccess, x: i32, y: i32, z: i32) void {
    oop.virtual(BlockTrapDoor, "setBlockBoundsForBlockRender", self, .{access.getBlockMetadata(x, y, z)});
}

/// java: BlockTrapDoor.setBlockBoundsForItemRender()V
pub fn setBlockBoundsForItemRender(self: *BlockTrapDoor) void {
    const thickness: f32 = 3.0 / 16.0;
    self.base.setBlockBounds(0.0, 0.5 - thickness / 2.0, 0.0, 1.0, 0.5 + thickness / 2.0, 1.0);
}

/// java: BlockTrapDoor.setBlockBoundsForBlockRender(I)V
pub fn setBlockBoundsForBlockRender(self: *BlockTrapDoor, meta: i32) void {
    const thickness: f32 = 3.0 / 16.0;
    self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, thickness, 1.0);
    if (isTrapdoorOpen(meta)) {
        if ((meta & 3) == 0) {
            self.base.setBlockBounds(0.0, 0.0, 1.0 - thickness, 1.0, 1.0, 1.0);
        }
        if ((meta & 3) == 1) {
            self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, thickness);
        }
        if ((meta & 3) == 2) {
            self.base.setBlockBounds(1.0 - thickness, 0.0, 0.0, 1.0, 1.0, 1.0);
        }
        if ((meta & 3) == 3) {
            self.base.setBlockBounds(0.0, 0.0, 0.0, thickness, 1.0, 1.0);
        }
    }
}

/// java: BlockTrapDoor.onBlockClicked(LWorld;IIILEntityPlayer;)V
pub fn onBlockClicked(self: *BlockTrapDoor, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) void {
    _ = oop.virtual(BlockTrapDoor, "blockActivated", self, .{ world, x, y, z, player });
}

/// java: BlockTrapDoor.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(self: *BlockTrapDoor, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) bool {
    if (self.base.block_material == Material.iron) {
        return true;
    } else {
        const meta = world.getBlockMetadata(x, y, z);
        world.setBlockMetadataWithNotify(x, y, z, meta ^ 4);
        world.playAuxSFXFrom(player, 1003, x, y, z, 0);
        return true;
    }
}

/// java: BlockTrapDoor.onPoweredBlockChange(LWorld;IIIZ)V
pub fn onPoweredBlockChange(_: *BlockTrapDoor, world: *World, x: i32, y: i32, z: i32, powered: bool) void {
    const meta = world.getBlockMetadata(x, y, z);
    const is_open = (meta & 4) > 0;
    if (is_open != powered) {
        world.setBlockMetadataWithNotify(x, y, z, meta ^ 4);
        world.playAuxSFXFrom(null, 1003, x, y, z, 0);
    }
}

/// java: BlockTrapDoor.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockTrapDoor, world: *World, x: i32, y: i32, z: i32, neighbor_id: i32) void {
    if (!world.isMultiplayerWorld()) {
        const meta = world.getBlockMetadata(x, y, z);
        var check_x = x;
        var check_z = z;
        if ((meta & 3) == 0) {
            check_z = z + 1;
        }
        if ((meta & 3) == 1) {
            check_z -= 1;
        }
        if ((meta & 3) == 2) {
            check_x = x + 1;
        }
        if ((meta & 3) == 3) {
            check_x -= 1;
        }
        if (!world.isBlockNormalCube(check_x, y, check_z)) {
            _ = world.setBlockWithNotify(x, y, z, 0);
            self.base.dropBlockAsItem(world, x, y, z, meta);
        }
        if (neighbor_id > 0 and oop.virtual(Block, "canProvidePower", Block.blocksList[@intCast(neighbor_id)].?, .{})) {
            const powered = world.isBlockIndirectlyGettingPowered(x, y, z);
            oop.virtual(BlockTrapDoor, "onPoweredBlockChange", self, .{ world, x, y, z, powered });
        }
    }
}

/// java: BlockTrapDoor.collisionRayTrace(LWorld;IIILVec3D;LVec3D;)LMovingObjectPosition;
pub fn collisionRayTrace(self: *BlockTrapDoor, world: *World, x: i32, y: i32, z: i32, from: Vec3D, to: Vec3D) ?MovingObjectPosition {
    oop.virtual(BlockTrapDoor, "setBlockBoundsBasedOnState", self, .{ world.blockAccess(), x, y, z });
    return oop.super(BlockTrapDoor, "collisionRayTrace", self, .{ world, x, y, z, from, to });
}

/// java: BlockTrapDoor.onBlockPlaced(LWorld;IIII)V
pub fn onBlockPlaced(_: *BlockTrapDoor, world: *World, x: i32, y: i32, z: i32, side: i32) void {
    var meta: i8 = 0;
    if (side == 2) {
        meta = 0;
    }
    if (side == 3) {
        meta = 1;
    }
    if (side == 4) {
        meta = 2;
    }
    if (side == 5) {
        meta = 3;
    }
    world.setBlockMetadataWithNotify(x, y, z, meta);
}

/// java: BlockTrapDoor.canPlaceBlockOnSide(LWorld;IIII)Z
pub fn canPlaceBlockOnSide(_: *BlockTrapDoor, world: *World, x: i32, y: i32, z: i32, side: i32) bool {
    if (side == 0) {
        return false;
    } else if (side == 1) {
        return false;
    } else {
        var check_x = x;
        var check_z = z;
        if (side == 2) {
            check_z += 1;
        }
        if (side == 3) {
            check_z -= 1;
        }
        if (side == 4) {
            check_x += 1;
        }
        if (side == 5) {
            check_x -= 1;
        }
        return world.isBlockNormalCube(check_x, y, check_z);
    }
}

/// java: BlockTrapDoor.isTrapdoorOpen(I)Z
pub fn isTrapdoorOpen(meta: i32) bool {
    return (meta & 4) != 0;
}
