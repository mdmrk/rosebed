const java = @import("java");
const oop = java.oop;

const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const Items = @import("../item/Items.zig");
const Material = @import("Material.zig");
const MovingObjectPosition = @import("../util/MovingObjectPosition.zig");
const Vec3D = @import("../util/Vec3D.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");

const BlockDoor = @This();

pub const Base = Block;

base: Block,

/// java: BlockDoor.<init>(ILMaterial;)V
pub fn init(self: *BlockDoor, kind: Block.Kind, id: i32, material: *Material) void {
    self.base.init(kind, id, material);
    self.base.block_index_in_texture = 97;
    if (material == Material.iron) {
        self.base.block_index_in_texture += 1;
    }
    const half: f32 = 0.5;
    const full: f32 = 1.0;
    self.base.setBlockBounds(half - half, 0.0, half - half, half + half, full, half + half);
}

/// java: BlockDoor.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockDoor, face: i32, meta: i32) i32 {
    if (face != 0 and face != 1) {
        const state = self.getState(meta);
        if ((state == 0 or state == 2) ^ (face <= 3)) {
            return self.base.block_index_in_texture;
        } else {
            var tex = @divTrunc(state, 2) + ((face & 1) ^ state);
            tex += @divTrunc(meta & 4, 4);
            var result = self.base.block_index_in_texture - (meta & 8) * 2;
            if ((tex & 1) != 0) {
                result = 0 -% result;
            }
            return result;
        }
    } else {
        return self.base.block_index_in_texture;
    }
}

/// java: BlockDoor.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockDoor) bool {
    return false;
}

/// java: BlockDoor.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockDoor) bool {
    return false;
}

/// java: BlockDoor.getRenderType()I
pub fn getRenderType(_: *BlockDoor) i32 {
    return 7;
}

/// java: BlockDoor.getSelectedBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getSelectedBoundingBoxFromPool(self: *BlockDoor, world: *World, x: i32, y: i32, z: i32) *AxisAlignedBB {
    oop.virtual(BlockDoor, "setBlockBoundsBasedOnState", self, .{ world.blockAccess(), x, y, z });
    return oop.super(BlockDoor, "getSelectedBoundingBoxFromPool", self, .{ world, x, y, z });
}

/// java: BlockDoor.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(self: *BlockDoor, world: *World, x: i32, y: i32, z: i32) ?*AxisAlignedBB {
    oop.virtual(BlockDoor, "setBlockBoundsBasedOnState", self, .{ world.blockAccess(), x, y, z });
    return oop.super(BlockDoor, "getCollisionBoundingBoxFromPool", self, .{ world, x, y, z });
}

/// java: BlockDoor.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(self: *BlockDoor, access: IBlockAccess, x: i32, y: i32, z: i32) void {
    self.setDoorRotation(self.getState(access.getBlockMetadata(x, y, z)));
}

/// java: BlockDoor.setDoorRotation(I)V
pub fn setDoorRotation(self: *BlockDoor, state: i32) void {
    const thickness: f32 = 3.0 / 16.0;
    self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 2.0, 1.0);
    if (state == 0) {
        self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, thickness);
    }
    if (state == 1) {
        self.base.setBlockBounds(1.0 - thickness, 0.0, 0.0, 1.0, 1.0, 1.0);
    }
    if (state == 2) {
        self.base.setBlockBounds(0.0, 0.0, 1.0 - thickness, 1.0, 1.0, 1.0);
    }
    if (state == 3) {
        self.base.setBlockBounds(0.0, 0.0, 0.0, thickness, 1.0, 1.0);
    }
}

/// java: BlockDoor.onBlockClicked(LWorld;IIILEntityPlayer;)V
pub fn onBlockClicked(self: *BlockDoor, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) void {
    _ = oop.virtual(BlockDoor, "blockActivated", self, .{ world, x, y, z, player });
}

/// java: BlockDoor.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(self: *BlockDoor, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) bool {
    if (self.base.block_material == Material.iron) {
        return true;
    } else {
        const meta = world.getBlockMetadata(x, y, z);
        if ((meta & 8) != 0) {
            if (world.getBlockId(x, y - 1, z) == self.base.block_id) {
                _ = oop.virtual(BlockDoor, "blockActivated", self, .{ world, x, y - 1, z, player });
            }
            return true;
        } else {
            if (world.getBlockId(x, y + 1, z) == self.base.block_id) {
                world.setBlockMetadataWithNotify(x, y + 1, z, (meta ^ 4) + 8);
            }
            world.setBlockMetadataWithNotify(x, y, z, meta ^ 4);
            world.markBlocksDirty(x, y - 1, z, x, y, z);
            world.playAuxSFXFrom(player, 1003, x, y, z, 0);
            return true;
        }
    }
}

/// java: BlockDoor.onPoweredBlockChange(LWorld;IIIZ)V
pub fn onPoweredBlockChange(self: *BlockDoor, world: *World, x: i32, y: i32, z: i32, powered: bool) void {
    const meta = world.getBlockMetadata(x, y, z);
    if ((meta & 8) != 0) {
        if (world.getBlockId(x, y - 1, z) == self.base.block_id) {
            oop.virtual(BlockDoor, "onPoweredBlockChange", self, .{ world, x, y - 1, z, powered });
        }
    } else {
        const was_open = (world.getBlockMetadata(x, y, z) & 4) > 0;
        if (was_open != powered) {
            if (world.getBlockId(x, y + 1, z) == self.base.block_id) {
                world.setBlockMetadataWithNotify(x, y + 1, z, (meta ^ 4) + 8);
            }
            world.setBlockMetadataWithNotify(x, y, z, meta ^ 4);
            world.markBlocksDirty(x, y - 1, z, x, y, z);
            world.playAuxSFXFrom(null, 1003, x, y, z, 0);
        }
    }
}

/// java: BlockDoor.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockDoor, world: *World, x: i32, y: i32, z: i32, neighbor_id: i32) void {
    const meta = world.getBlockMetadata(x, y, z);
    if ((meta & 8) != 0) {
        if (world.getBlockId(x, y - 1, z) != self.base.block_id) {
            _ = world.setBlockWithNotify(x, y, z, 0);
        }
        if (neighbor_id > 0 and neighbor_id < 256 and oop.virtual(Block, "canProvidePower", Block.blocksList[@intCast(neighbor_id)].?, .{})) {
            oop.virtual(BlockDoor, "onNeighborBlockChange", self, .{ world, x, y - 1, z, neighbor_id });
        }
    } else {
        var removed: bool = false;
        if (world.getBlockId(x, y + 1, z) != self.base.block_id) {
            _ = world.setBlockWithNotify(x, y, z, 0);
            removed = true;
        }
        if (!world.isBlockNormalCube(x, y - 1, z)) {
            _ = world.setBlockWithNotify(x, y, z, 0);
            removed = true;
            if (world.getBlockId(x, y + 1, z) == self.base.block_id) {
                _ = world.setBlockWithNotify(x, y + 1, z, 0);
            }
        }
        if (removed) {
            if (!world.isMultiplayerWorld()) {
                self.base.dropBlockAsItem(world, x, y, z, meta);
            }
        } else if (neighbor_id > 0 and neighbor_id < 256 and oop.virtual(Block, "canProvidePower", Block.blocksList[@intCast(neighbor_id)].?, .{})) {
            const powered = world.isBlockIndirectlyGettingPowered(x, y, z) or world.isBlockIndirectlyGettingPowered(x, y + 1, z);
            oop.virtual(BlockDoor, "onPoweredBlockChange", self, .{ world, x, y, z, powered });
        }
    }
}

/// java: BlockDoor.idDropped(ILjava/util/Random;)I
pub fn idDropped(self: *BlockDoor, meta: i32, _: *java.Random) i32 {
    return if ((meta & 8) != 0) 0 else if (self.base.block_material == Material.iron) Items.id.doorSteel else Items.id.doorWood;
}

/// java: BlockDoor.collisionRayTrace(LWorld;IIILVec3D;LVec3D;)LMovingObjectPosition;
pub fn collisionRayTrace(self: *BlockDoor, world: *World, x: i32, y: i32, z: i32, from: Vec3D, to: Vec3D) ?MovingObjectPosition {
    oop.virtual(BlockDoor, "setBlockBoundsBasedOnState", self, .{ world.blockAccess(), x, y, z });
    return oop.super(BlockDoor, "collisionRayTrace", self, .{ world, x, y, z, from, to });
}

/// java: BlockDoor.getState(I)I
pub fn getState(_: *BlockDoor, meta: i32) i32 {
    return if ((meta & 4) == 0) (meta -% 1) & 3 else meta & 3;
}

/// java: BlockDoor.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(self: *BlockDoor, world: *World, x: i32, y: i32, z: i32) bool {
    return if (y >= 127) false else world.isBlockNormalCube(x, y - 1, z) and oop.super(BlockDoor, "canPlaceBlockAt", self, .{ world, x, y, z }) and oop.super(BlockDoor, "canPlaceBlockAt", self, .{ world, x, y + 1, z });
}

/// java: BlockDoor.isOpen(I)Z
pub fn isOpen(meta: i32) bool {
    return (meta & 4) != 0;
}

/// java: BlockDoor.getMobilityFlag()I
pub fn getMobilityFlag(_: *BlockDoor) i32 {
    return 1;
}
