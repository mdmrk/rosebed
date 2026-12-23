const java = @import("java");

const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Material = @import("Material.zig");

const EnumMobTypeFile = @import("../util/EnumMobType.zig");
const EnumMobType = EnumMobTypeFile.EnumMobType;

const BlockPressurePlate = @This();

pub const Base = Block;

base: Block,
trigger_mob_type: EnumMobType,

/// java: BlockPressurePlate.<init>(IILEnumMobType;LMaterial;)V
pub fn init(self: *BlockPressurePlate, kind: Block.Kind, id: i32, texture: i32, trigger_mob_type: EnumMobType, material: *Material) void {
    self.base.initWithTexture(kind, id, texture, material);
    self.trigger_mob_type = trigger_mob_type;
    _ = self.base.setTickOnLoad(true);
    const inset: f32 = 1.0 / 16.0;
    self.base.setBlockBounds(inset, 0.0, inset, 1.0 - inset, 0.03125, 1.0 - inset);
}

/// java: BlockPressurePlate.tickRate()I
pub fn tickRate(_: *BlockPressurePlate) i32 {
    return 20;
}

/// java: BlockPressurePlate.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockPressurePlate, _: *World, _: i32, _: i32, _: i32) ?*AxisAlignedBB {
    return null;
}

/// java: BlockPressurePlate.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockPressurePlate) bool {
    return false;
}

/// java: BlockPressurePlate.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockPressurePlate) bool {
    return false;
}

/// java: BlockPressurePlate.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(_: *BlockPressurePlate, world: *World, x: i32, y: i32, z: i32) bool {
    return world.isBlockNormalCube(x, y - 1, z);
}

/// java: BlockPressurePlate.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(_: *BlockPressurePlate, _: *World, _: i32, _: i32, _: i32) void {}

/// java: BlockPressurePlate.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockPressurePlate, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    var broken: bool = false;
    if (!world.isBlockNormalCube(x, y - 1, z)) {
        broken = true;
    }

    if (broken) {
        self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
        _ = world.setBlockWithNotify(x, y, z, 0);
    }
}

/// java: BlockPressurePlate.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockPressurePlate, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    if (!world.isMultiplayerWorld()) {
        if (world.getBlockMetadata(x, y, z) != 0) {
            self.setStateIfMobInteractsWithPlate(world, x, y, z);
        }
    }
}

/// java: BlockPressurePlate.onEntityCollidedWithBlock(LWorld;IIILEntity;)V
pub fn onEntityCollidedWithBlock(self: *BlockPressurePlate, world: *World, x: i32, y: i32, z: i32, _: *Entity) void {
    if (!world.isMultiplayerWorld()) {
        if (world.getBlockMetadata(x, y, z) != 1) {
            self.setStateIfMobInteractsWithPlate(world, x, y, z);
        }
    }
}

/// java: BlockPressurePlate.setStateIfMobInteractsWithPlate(LWorld;III)V
pub fn setStateIfMobInteractsWithPlate(self: *BlockPressurePlate, world: *World, x: i32, y: i32, z: i32) void {
    const was_pressed = world.getBlockMetadata(x, y, z) == 1;
    const inset: f32 = 2.0 / 16.0;
    const box = AxisAlignedBB.getBoundingBoxFromPool(
        @as(f32, @floatFromInt(x)) + inset,
        @floatFromInt(y),
        @as(f32, @floatFromInt(z)) + inset,
        @as(f32, @floatFromInt(x + 1)) - inset,
        @as(f64, @floatFromInt(y)) + 0.25,
        @as(f32, @floatFromInt(z + 1)) - inset,
    );
    const count = switch (self.trigger_mob_type) {
        .everything => world.getEntitiesWithinAABBExcludingEntity(null, box).len,
        .mobs => found: {
            const living = world.getEntitiesWithinAABB(EntityLiving, box);
            defer world.gpa.free(living);
            break :found living.len;
        },
        .players => found: {
            const players = world.getEntitiesWithinAABB(EntityPlayer, box);
            defer world.gpa.free(players);
            break :found players.len;
        },
    };
    const is_pressed = count > 0;

    if (is_pressed and !was_pressed) {
        world.setBlockMetadataWithNotify(x, y, z, 1);
        world.notifyBlocksOfNeighborChange(x, y, z, self.base.block_id);
        world.notifyBlocksOfNeighborChange(x, y - 1, z, self.base.block_id);
        world.markBlocksDirty(x, y, z, x, y, z);
        world.playSoundEffect(@as(f64, @floatFromInt(x)) + 0.5, @as(f64, @floatFromInt(y)) + 0.1, @as(f64, @floatFromInt(z)) + 0.5, "random.click", 0.3, 0.6);
    }

    if (!is_pressed and was_pressed) {
        world.setBlockMetadataWithNotify(x, y, z, 0);
        world.notifyBlocksOfNeighborChange(x, y, z, self.base.block_id);
        world.notifyBlocksOfNeighborChange(x, y - 1, z, self.base.block_id);
        world.markBlocksDirty(x, y, z, x, y, z);
        world.playSoundEffect(@as(f64, @floatFromInt(x)) + 0.5, @as(f64, @floatFromInt(y)) + 0.1, @as(f64, @floatFromInt(z)) + 0.5, "random.click", 0.3, 0.5);
    }

    if (is_pressed) {
        world.scheduleBlockUpdate(x, y, z, self.base.block_id, self.tickRate());
    }
}

/// java: BlockPressurePlate.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(self: *BlockPressurePlate, world: *World, x: i32, y: i32, z: i32) void {
    const meta = world.getBlockMetadata(x, y, z);
    if (meta > 0) {
        world.notifyBlocksOfNeighborChange(x, y, z, self.base.block_id);
        world.notifyBlocksOfNeighborChange(x, y - 1, z, self.base.block_id);
    }

    self.base.onBlockRemoval(world, x, y, z);
}

/// java: BlockPressurePlate.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(self: *BlockPressurePlate, access: IBlockAccess, x: i32, y: i32, z: i32) void {
    const pressed = access.getBlockMetadata(x, y, z) == 1;
    const inset: f32 = 1.0 / 16.0;
    if (pressed) {
        self.base.setBlockBounds(inset, 0.0, inset, 1.0 - inset, 0.03125, 1.0 - inset);
    } else {
        self.base.setBlockBounds(inset, 0.0, inset, 1.0 - inset, 1.0 / 16.0, 1.0 - inset);
    }
}

/// java: BlockPressurePlate.isPoweringTo(LIBlockAccess;IIII)Z
pub fn isPoweringTo(_: *BlockPressurePlate, access: IBlockAccess, x: i32, y: i32, z: i32, _: i32) bool {
    return access.getBlockMetadata(x, y, z) > 0;
}

/// java: BlockPressurePlate.isIndirectlyPoweringTo(LWorld;IIII)Z
pub fn isIndirectlyPoweringTo(_: *BlockPressurePlate, world: *World, x: i32, y: i32, z: i32, face: i32) bool {
    return if (world.getBlockMetadata(x, y, z) == 0) false else face == 1;
}

/// java: BlockPressurePlate.canProvidePower()Z
pub fn canProvidePower(_: *BlockPressurePlate) bool {
    return true;
}

/// java: BlockPressurePlate.setBlockBoundsForItemRender()V
pub fn setBlockBoundsForItemRender(self: *BlockPressurePlate) void {
    const a: f32 = 0.5;
    const b: f32 = 2.0 / 16.0;
    const c: f32 = 0.5;
    self.base.setBlockBounds(0.5 - a, 0.5 - b, 0.5 - c, 0.5 + a, 0.5 + b, 0.5 + c);
}

/// java: BlockPressurePlate.getMobilityFlag()I
pub fn getMobilityFlag(_: *BlockPressurePlate) i32 {
    return 1;
}
