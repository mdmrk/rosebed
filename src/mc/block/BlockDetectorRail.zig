const java = @import("java");
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const BlockRail = @import("BlockRail.zig");

// TODO(port: EntityMinecart)
const EntityMinecart = opaque {};

const BlockDetectorRail = @This();

pub const Base = BlockRail;

base: BlockRail,

/// java: BlockDetectorRail.<init>(II)V
pub fn init(self: *BlockDetectorRail, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.init(kind, id, texture, true);
    _ = self.base.base.setTickOnLoad(true);
}

/// java: BlockDetectorRail.tickRate()I
pub fn tickRate(_: *BlockDetectorRail) i32 {
    return 20;
}

/// java: BlockDetectorRail.canProvidePower()Z
pub fn canProvidePower(_: *BlockDetectorRail) bool {
    return true;
}

/// java: BlockDetectorRail.onEntityCollidedWithBlock(LWorld;IIILEntity;)V
pub fn onEntityCollidedWithBlock(self: *BlockDetectorRail, world: *World, x: i32, y: i32, z: i32, _: *Entity) void {
    if (!world.isMultiplayerWorld()) {
        const meta = world.getBlockMetadata(x, y, z);
        if ((meta & 8) == 0) {
            self.setStateIfMinecartInteractsWithRail(world, x, y, z, meta);
        }
    }
}

/// java: BlockDetectorRail.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockDetectorRail, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    if (!world.isMultiplayerWorld()) {
        const meta = world.getBlockMetadata(x, y, z);
        if ((meta & 8) != 0) {
            self.setStateIfMinecartInteractsWithRail(world, x, y, z, meta);
        }
    }
}

/// java: BlockDetectorRail.isPoweringTo(LIBlockAccess;IIII)Z
pub fn isPoweringTo(_: *BlockDetectorRail, access: IBlockAccess, x: i32, y: i32, z: i32, _: i32) bool {
    return (access.getBlockMetadata(x, y, z) & 8) != 0;
}

/// java: BlockDetectorRail.isIndirectlyPoweringTo(LWorld;IIII)Z
pub fn isIndirectlyPoweringTo(_: *BlockDetectorRail, world: *World, x: i32, y: i32, z: i32, face: i32) bool {
    return if ((world.getBlockMetadata(x, y, z) & 8) == 0) false else face == 1;
}

/// java: BlockDetectorRail.setStateIfMinecartInteractsWithRail(LWorld;IIII)V
fn setStateIfMinecartInteractsWithRail(self: *BlockDetectorRail, world: *World, x: i32, y: i32, z: i32, meta: i32) void {
    const was_powered = (meta & 8) != 0;
    var has_minecart = false;
    const inset: f32 = 2.0 / 16.0;
    const minecarts = world.getEntitiesWithinAABB(EntityMinecart, AxisAlignedBB.getBoundingBoxFromPool(
        @as(f32, @floatFromInt(x)) + inset,
        @floatFromInt(y),
        @as(f32, @floatFromInt(z)) + inset,
        @as(f32, @floatFromInt(x +% 1)) - inset,
        @as(f64, @floatFromInt(y)) + 0.25,
        @as(f32, @floatFromInt(z +% 1)) - inset,
    ));
    defer world.gpa.free(minecarts);
    if (minecarts.len > 0) {
        has_minecart = true;
    }

    if (has_minecart and !was_powered) {
        world.setBlockMetadataWithNotify(x, y, z, meta | 8);
        world.notifyBlocksOfNeighborChange(x, y, z, self.base.base.block_id);
        world.notifyBlocksOfNeighborChange(x, y -% 1, z, self.base.base.block_id);
        world.markBlocksDirty(x, y, z, x, y, z);
    }

    if (!has_minecart and was_powered) {
        world.setBlockMetadataWithNotify(x, y, z, meta & 7);
        world.notifyBlocksOfNeighborChange(x, y, z, self.base.base.block_id);
        world.notifyBlocksOfNeighborChange(x, y -% 1, z, self.base.base.block_id);
        world.markBlocksDirty(x, y, z, x, y, z);
    }

    if (has_minecart) {
        world.scheduleBlockUpdate(x, y, z, self.base.base.block_id, oop.virtual(BlockDetectorRail, "tickRate", self, .{}));
    }
}
