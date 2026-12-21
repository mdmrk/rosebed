const std = @import("std");
const java = @import("java");
const oop = java.oop;

const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const PistonBlockTextures = @import("../util/PistonBlockTextures.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockPistonExtension = @This();

pub const Base = Block;

base: Block,
field_31053_a: i32 = -1,

/// java: BlockPistonExtension.<init>(II)V
pub fn init(self: *BlockPistonExtension, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.field_31067_B);
    _ = self.base.setStepSound(Block.soundStoneFootstep);
    _ = self.base.setHardness(0.5);
}

/// java: BlockPistonExtension.func_31052_a_(I)V
pub fn setField31053A(self: *BlockPistonExtension, value: i32) void {
    self.field_31053_a = value;
}

/// java: BlockPistonExtension.func_31051_a()V
pub fn resetField31053A(self: *BlockPistonExtension) void {
    self.field_31053_a = -1;
}

/// java: BlockPistonExtension.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(self: *BlockPistonExtension, world: *World, x_in: i32, y: i32, z: i32) void {
    oop.super(BlockPistonExtension, "onBlockRemoval", self, .{ world, x_in, y, z });
    var meta = world.getBlockMetadata(x_in, y, z);
    const dir = func_31050_c(meta);
    const tex_idx: usize = @intCast(PistonBlockTextures.field_31057_a[@intCast(dir)]);
    const x = x_in + PistonBlockTextures.field_31056_b[tex_idx];
    const y2 = y + PistonBlockTextures.field_31059_c[tex_idx];
    const z2 = z + PistonBlockTextures.field_31058_d[tex_idx];
    const block_id = world.getBlockId(x, y2, z2);
    if (block_id == Blocks.id.pistonBase or block_id == Blocks.id.pistonStickyBase) {
        meta = world.getBlockMetadata(x, y2, z2);
        if (BlockPistonBase.isPowered(meta)) {
            _ = oop.virtual(Block, "dropBlockAsItem", Block.blocksList[@intCast(block_id)].?, .{ world, x, y2, z2, meta });
            _ = world.setBlockWithNotify(x, y2, z2, 0);
        }
    }
}

/// java: BlockPistonExtension.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockPistonExtension, face: i32, meta: i32) i32 {
    const dir = func_31050_c(meta);
    if (face == dir) {
        if (self.field_31053_a >= 0) return self.field_31053_a;
        return if ((meta & 8) != 0) self.base.block_index_in_texture - 1 else self.base.block_index_in_texture;
    } else {
        return if (face == PistonBlockTextures.field_31057_a[@intCast(dir)]) 107 else 108;
    }
}

/// java: BlockPistonExtension.getRenderType()I (client only)
pub fn getRenderType(_: *BlockPistonExtension) i32 {
    return 17;
}

/// java: BlockPistonExtension.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockPistonExtension) bool {
    return false;
}

/// java: BlockPistonExtension.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockPistonExtension) bool {
    return false;
}

/// java: BlockPistonExtension.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(_: *BlockPistonExtension, _: *World, _: i32, _: i32, _: i32) bool {
    return false;
}

/// java: BlockPistonExtension.canPlaceBlockOnSide(LWorld;IIII)Z
pub fn canPlaceBlockOnSide(_: *BlockPistonExtension, _: *World, _: i32, _: i32, _: i32, _: i32) bool {
    return false;
}

/// java: BlockPistonExtension.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockPistonExtension, _: *java.Random) i32 {
    return 0;
}

/// java: BlockPistonExtension.getCollidingBoundingBoxes(LWorld;IIILAxisAlignedBB;Ljava/util/ArrayList;)V
pub fn getCollidingBoundingBoxes(self: *BlockPistonExtension, gpa: std.mem.Allocator, world: *World, x: i32, y: i32, z: i32, mask: *AxisAlignedBB, list: *std.ArrayList(*AxisAlignedBB)) void {
    const meta = world.getBlockMetadata(x, y, z);
    const dir = func_31050_c(meta);
    switch (dir) {
        0 => {
            self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 0.25, 1.0);
            oop.super(BlockPistonExtension, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
            self.base.setBlockBounds(6.0 / 16.0, 0.25, 6.0 / 16.0, 10.0 / 16.0, 1.0, 10.0 / 16.0);
            oop.super(BlockPistonExtension, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
        },
        1 => {
            self.base.setBlockBounds(0.0, 12.0 / 16.0, 0.0, 1.0, 1.0, 1.0);
            oop.super(BlockPistonExtension, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
            self.base.setBlockBounds(6.0 / 16.0, 0.0, 6.0 / 16.0, 10.0 / 16.0, 12.0 / 16.0, 10.0 / 16.0);
            oop.super(BlockPistonExtension, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
        },
        2 => {
            self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 0.25);
            oop.super(BlockPistonExtension, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
            self.base.setBlockBounds(0.25, 6.0 / 16.0, 0.25, 12.0 / 16.0, 10.0 / 16.0, 1.0);
            oop.super(BlockPistonExtension, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
        },
        3 => {
            self.base.setBlockBounds(0.0, 0.0, 12.0 / 16.0, 1.0, 1.0, 1.0);
            oop.super(BlockPistonExtension, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
            self.base.setBlockBounds(0.25, 6.0 / 16.0, 0.0, 12.0 / 16.0, 10.0 / 16.0, 12.0 / 16.0);
            oop.super(BlockPistonExtension, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
        },
        4 => {
            self.base.setBlockBounds(0.0, 0.0, 0.0, 0.25, 1.0, 1.0);
            oop.super(BlockPistonExtension, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
            self.base.setBlockBounds(6.0 / 16.0, 0.25, 0.25, 10.0 / 16.0, 12.0 / 16.0, 1.0);
            oop.super(BlockPistonExtension, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
        },
        5 => {
            self.base.setBlockBounds(12.0 / 16.0, 0.0, 0.0, 1.0, 1.0, 1.0);
            oop.super(BlockPistonExtension, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
            self.base.setBlockBounds(0.0, 6.0 / 16.0, 0.25, 12.0 / 16.0, 10.0 / 16.0, 12.0 / 16.0);
            oop.super(BlockPistonExtension, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
        },
        else => {},
    }
    self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 1.0);
}

/// java: BlockPistonExtension.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(self: *BlockPistonExtension, access: IBlockAccess, x: i32, y: i32, z: i32) void {
    const meta = access.getBlockMetadata(x, y, z);
    const dir = func_31050_c(meta);
    switch (dir) {
        0 => self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 0.25, 1.0),
        1 => self.base.setBlockBounds(0.0, 12.0 / 16.0, 0.0, 1.0, 1.0, 1.0),
        2 => self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 0.25),
        3 => self.base.setBlockBounds(0.0, 0.0, 12.0 / 16.0, 1.0, 1.0, 1.0),
        4 => self.base.setBlockBounds(0.0, 0.0, 0.0, 0.25, 1.0, 1.0),
        5 => self.base.setBlockBounds(12.0 / 16.0, 0.0, 0.0, 1.0, 1.0, 1.0),
        else => {},
    }
}

/// java: BlockPistonExtension.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(_: *BlockPistonExtension, world: *World, x: i32, y: i32, z: i32, neighbor_id: i32) void {
    const meta = world.getBlockMetadata(x, y, z);
    const dir = func_31050_c(meta);
    const tex_idx: usize = @intCast(PistonBlockTextures.field_31057_a[@intCast(dir)]);
    const px = x - PistonBlockTextures.field_31056_b[tex_idx];
    const py = y - PistonBlockTextures.field_31059_c[tex_idx];
    const pz = z - PistonBlockTextures.field_31058_d[tex_idx];
    const block_id = world.getBlockId(px, py, pz);
    if (block_id != Blocks.id.pistonBase and block_id != Blocks.id.pistonStickyBase) {
        _ = world.setBlockWithNotify(x, y, z, 0);
    } else {
        _ = oop.virtual(Block, "onNeighborBlockChange", Block.blocksList[@intCast(block_id)].?, .{ world, px, py, pz, neighbor_id });
    }
}

/// java: BlockPistonExtension.func_31050_c(I)I
pub fn func_31050_c(meta: i32) i32 {
    return meta & 7;
}

// TODO(port: BlockPistonBase)
const BlockPistonBase = struct {
    pub fn isPowered(_: i32) bool {
        @panic("TODO(port: BlockPistonBase)");
    }
};
