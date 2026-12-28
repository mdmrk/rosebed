const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Vec3D = @import("../util/Vec3D.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");

const BlockStairs = @This();

pub const Base = Block;

base: Block,
model_block: *Block,

/// java: BlockStairs.<init>(ILBlock;)V
pub fn init(self: *BlockStairs, kind: Block.Kind, id: i32, model_block: *Block) void {
    self.base.initWithTexture(kind, id, model_block.block_index_in_texture, model_block.block_material);
    self.model_block = model_block;
    _ = self.base.setHardness(model_block.block_hardness);
    _ = self.base.setResistance(model_block.block_resistance / 3.0);
    _ = self.base.setStepSound(model_block.step_sound);
    _ = self.base.setLightOpacity(255);
}

/// java: BlockStairs.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(self: *BlockStairs, _: IBlockAccess, _: i32, _: i32, _: i32) void {
    self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 1.0);
}

/// java: BlockStairs.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(self: *BlockStairs, world: *World, x: i32, y: i32, z: i32) ?*AxisAlignedBB {
    return oop.super(BlockStairs, "getCollisionBoundingBoxFromPool", self, .{ world, x, y, z });
}

/// java: BlockStairs.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockStairs) bool {
    return false;
}

/// java: BlockStairs.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockStairs) bool {
    return false;
}

/// java: BlockStairs.getRenderType()I (client only)
pub fn getRenderType(_: *BlockStairs) i32 {
    return 10;
}

/// java: BlockStairs.shouldSideBeRendered(LIBlockAccess;IIII)Z (client only)
pub fn shouldSideBeRendered(self: *BlockStairs, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) bool {
    return oop.super(BlockStairs, "shouldSideBeRendered", self, .{ access, x, y, z, face });
}

/// java: BlockStairs.getCollidingBoundingBoxes(LWorld;IIILAxisAlignedBB;Ljava/util/ArrayList;)V
pub fn getCollidingBoundingBoxes(self: *BlockStairs, gpa: std.mem.Allocator, world: *World, x: i32, y: i32, z: i32, mask: *AxisAlignedBB, list: *std.ArrayList(*AxisAlignedBB)) void {
    const meta = world.getBlockMetadata(x, y, z);
    switch (meta) {
        0 => {
            self.base.setBlockBounds(0.0, 0.0, 0.0, 0.5, 0.5, 1.0);
            oop.super(BlockStairs, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
            self.base.setBlockBounds(0.5, 0.0, 0.0, 1.0, 1.0, 1.0);
            oop.super(BlockStairs, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
        },
        1 => {
            self.base.setBlockBounds(0.0, 0.0, 0.0, 0.5, 1.0, 1.0);
            oop.super(BlockStairs, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
            self.base.setBlockBounds(0.5, 0.0, 0.0, 1.0, 0.5, 1.0);
            oop.super(BlockStairs, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
        },
        2 => {
            self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 0.5, 0.5);
            oop.super(BlockStairs, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
            self.base.setBlockBounds(0.0, 0.0, 0.5, 1.0, 1.0, 1.0);
            oop.super(BlockStairs, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
        },
        3 => {
            self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 0.5);
            oop.super(BlockStairs, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
            self.base.setBlockBounds(0.0, 0.0, 0.5, 1.0, 0.5, 1.0);
            oop.super(BlockStairs, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
        },
        else => {},
    }

    self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 1.0);
}

/// java: BlockStairs.randomDisplayTick(LWorld;IIILjava/util/Random;)V (client only)
pub fn randomDisplayTick(self: *BlockStairs, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    oop.virtual(Block, "randomDisplayTick", self.model_block, .{ world, x, y, z, rand });
}

/// java: BlockStairs.onBlockClicked(LWorld;IIILEntityPlayer;)V
pub fn onBlockClicked(self: *BlockStairs, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) void {
    oop.virtual(Block, "onBlockClicked", self.model_block, .{ world, x, y, z, player });
}

/// java: BlockStairs.onBlockDestroyedByPlayer(LWorld;IIII)V
pub fn onBlockDestroyedByPlayer(self: *BlockStairs, world: *World, x: i32, y: i32, z: i32, meta: i32) void {
    oop.virtual(Block, "onBlockDestroyedByPlayer", self.model_block, .{ world, x, y, z, meta });
}

/// java: BlockStairs.getBlockBrightness(LIBlockAccess;III)F (client only)
pub fn getBlockBrightness(self: *BlockStairs, access: IBlockAccess, x: i32, y: i32, z: i32) f32 {
    return oop.virtual(Block, "getBlockBrightness", self.model_block, .{ access, x, y, z });
}

/// java: BlockStairs.getExplosionResistance(LEntity;)F
pub fn getExplosionResistance(self: *BlockStairs, entity: ?*Entity) f32 {
    return oop.virtual(Block, "getExplosionResistance", self.model_block, .{entity});
}

/// java: BlockStairs.getRenderBlockPass()I (client only)
pub fn getRenderBlockPass(self: *BlockStairs) i32 {
    return oop.virtual(Block, "getRenderBlockPass", self.model_block, .{});
}

/// java: BlockStairs.idDropped(ILjava/util/Random;)I
pub fn idDropped(self: *BlockStairs, meta: i32, rand: *java.Random) i32 {
    return oop.virtual(Block, "idDropped", self.model_block, .{ meta, rand });
}

/// java: BlockStairs.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(self: *BlockStairs, rand: *java.Random) i32 {
    return oop.virtual(Block, "quantityDropped", self.model_block, .{rand});
}

/// java: BlockStairs.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockStairs, face: i32, meta: i32) i32 {
    return oop.virtual(Block, "getBlockTextureFromSideAndMetadata", self.model_block, .{ face, meta });
}

/// java: BlockStairs.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockStairs, face: i32) i32 {
    return oop.virtual(Block, "getBlockTextureFromSide", self.model_block, .{face});
}

/// java: BlockStairs.getBlockTexture(LIBlockAccess;IIII)I (client only)
pub fn getBlockTexture(self: *BlockStairs, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) i32 {
    return oop.virtual(Block, "getBlockTexture", self.model_block, .{ access, x, y, z, face });
}

/// java: BlockStairs.tickRate()I
pub fn tickRate(self: *BlockStairs) i32 {
    return oop.virtual(Block, "tickRate", self.model_block, .{});
}

/// java: BlockStairs.getSelectedBoundingBoxFromPool(LWorld;III)LAxisAlignedBB; (client only)
pub fn getSelectedBoundingBoxFromPool(self: *BlockStairs, world: *World, x: i32, y: i32, z: i32) *AxisAlignedBB {
    return oop.virtual(Block, "getSelectedBoundingBoxFromPool", self.model_block, .{ world, x, y, z });
}

/// java: BlockStairs.velocityToAddToEntity(LWorld;IIILEntity;LVec3D;)V
pub fn velocityToAddToEntity(self: *BlockStairs, world: *World, x: i32, y: i32, z: i32, entity: *Entity, velocity: *Vec3D) void {
    oop.virtual(Block, "velocityToAddToEntity", self.model_block, .{ world, x, y, z, entity, velocity });
}

/// java: BlockStairs.isCollidable()Z
pub fn isCollidable(self: *BlockStairs) bool {
    return oop.virtual(Block, "isCollidable", self.model_block, .{});
}

/// java: BlockStairs.canCollideCheck(IZ)Z
pub fn canCollideCheck(self: *BlockStairs, meta: i32, hit_liquid: bool) bool {
    return oop.virtual(Block, "canCollideCheck", self.model_block, .{ meta, hit_liquid });
}

/// java: BlockStairs.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(self: *BlockStairs, world: *World, x: i32, y: i32, z: i32) bool {
    return oop.virtual(Block, "canPlaceBlockAt", self.model_block, .{ world, x, y, z });
}

/// java: BlockStairs.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockStairs, world: *World, x: i32, y: i32, z: i32) void {
    oop.virtual(Block, "onNeighborBlockChange", &self.base, .{ world, x, y, z, 0 });
    oop.virtual(Block, "onBlockAdded", self.model_block, .{ world, x, y, z });
}

/// java: BlockStairs.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(self: *BlockStairs, world: *World, x: i32, y: i32, z: i32) void {
    oop.virtual(Block, "onBlockRemoval", self.model_block, .{ world, x, y, z });
}

/// java: BlockStairs.dropBlockAsItemWithChance(LWorld;IIIIF)V
pub fn dropBlockAsItemWithChance(self: *BlockStairs, world: *World, x: i32, y: i32, z: i32, meta: i32, chance: f32) void {
    oop.virtual(Block, "dropBlockAsItemWithChance", self.model_block, .{ world, x, y, z, meta, chance });
}

/// java: BlockStairs.onEntityWalking(LWorld;IIILEntity;)V
pub fn onEntityWalking(self: *BlockStairs, world: *World, x: i32, y: i32, z: i32, entity: *Entity) void {
    oop.virtual(Block, "onEntityWalking", self.model_block, .{ world, x, y, z, entity });
}

/// java: BlockStairs.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockStairs, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    oop.virtual(Block, "updateTick", self.model_block, .{ world, x, y, z, rand });
}

/// java: BlockStairs.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(self: *BlockStairs, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) bool {
    return oop.virtual(Block, "blockActivated", self.model_block, .{ world, x, y, z, player });
}

/// java: BlockStairs.onBlockDestroyedByExplosion(LWorld;III)V
pub fn onBlockDestroyedByExplosion(self: *BlockStairs, world: *World, x: i32, y: i32, z: i32) void {
    oop.virtual(Block, "onBlockDestroyedByExplosion", self.model_block, .{ world, x, y, z });
}

/// java: BlockStairs.onBlockPlacedBy(LWorld;IIILEntityLiving;)V
pub fn onBlockPlacedBy(_: *BlockStairs, world: *World, x: i32, y: i32, z: i32, entity: *EntityLiving) void {
    const dir = MathHelper.floorDouble(@as(f64, entity.base.rotation_yaw * 4.0 / 360.0) + 0.5) & 3;
    if (dir == 0) {
        world.setBlockMetadataWithNotify(x, y, z, 2);
    }

    if (dir == 1) {
        world.setBlockMetadataWithNotify(x, y, z, 1);
    }

    if (dir == 2) {
        world.setBlockMetadataWithNotify(x, y, z, 3);
    }

    if (dir == 3) {
        world.setBlockMetadataWithNotify(x, y, z, 0);
    }
}
