const std = @import("std");
const java = @import("java");
const oop = java.oop;

const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const MathHelper = @import("../util/MathHelper.zig");
const PistonBlockTextures = @import("../util/PistonBlockTextures.zig");
const Entity = @import("../entity/Entity.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");
const TileEntity = IBlockAccess.TileEntity;

const BlockPistonBase = @This();

pub const Base = Block;

base: Block,
is_sticky: bool = false,
field_31048_b: bool = false,

/// java: BlockPistonBase.<init>(IIZ)V
pub fn init(self: *BlockPistonBase, kind: Block.Kind, id: i32, texture: i32, sticky: bool) void {
    self.base.initWithTexture(kind, id, texture, Material.field_31067_B);
    self.is_sticky = sticky;
    _ = self.base.setStepSound(Block.soundStoneFootstep);
    _ = self.base.setHardness(0.5);
}

/// java: BlockPistonBase.func_31040_i()I
pub fn func_31040_i(self: *BlockPistonBase) i32 {
    return if (self.is_sticky) 106 else 107;
}

/// java: BlockPistonBase.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockPistonBase, face: i32, meta: i32) i32 {
    const orientation = func_31044_d(meta);
    if (orientation > 5) return self.base.block_index_in_texture;
    if (face == orientation) {
        return if (!isPowered(meta) and !(self.base.min_x > 0.0) and !(self.base.min_y > 0.0) and !(self.base.min_z > 0.0) and !(self.base.max_x < 1.0) and !(self.base.max_y < 1.0) and !(self.base.max_z < 1.0)) self.base.block_index_in_texture else 110;
    }
    return if (face == PistonBlockTextures.field_31057_a[@intCast(orientation)]) 109 else 108;
}

/// java: BlockPistonBase.getRenderType()I
pub fn getRenderType(_: *BlockPistonBase) i32 {
    return 16;
}

/// java: BlockPistonBase.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockPistonBase) bool {
    return false;
}

/// java: BlockPistonBase.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(_: *BlockPistonBase, _: *World, _: i32, _: i32, _: i32, _: *EntityPlayer) bool {
    return false;
}

/// java: BlockPistonBase.onBlockPlacedBy(LWorld;IIILEntityLiving;)V
pub fn onBlockPlacedBy(self: *BlockPistonBase, world: *World, x: i32, y: i32, z: i32, entity_living: *EntityLiving) void {
    const meta = func_31039_c(world, x, y, z, @ptrCast(@alignCast(entity_living)));
    world.setBlockMetadataWithNotify(x, y, z, meta);
    if (!world.isMultiplayerWorld()) {
        self.func_31043_h(world, x, y, z);
    }
}

/// java: BlockPistonBase.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockPistonBase, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    if (!world.isMultiplayerWorld() and !self.field_31048_b) {
        self.func_31043_h(world, x, y, z);
    }
}

/// java: BlockPistonBase.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockPistonBase, world: *World, x: i32, y: i32, z: i32) void {
    if (!world.isMultiplayerWorld() and world.getBlockTileEntity(x, y, z) == null) {
        self.func_31043_h(world, x, y, z);
    }
}

/// java: BlockPistonBase.func_31043_h(LWorld;III)V
fn func_31043_h(_: *BlockPistonBase, world: *World, x: i32, y: i32, z: i32) void {
    const meta = world.getBlockMetadata(x, y, z);
    const orientation = func_31044_d(meta);
    const powered = func_31041_f(world, x, y, z, orientation);
    if (meta != 7) {
        if (powered and !isPowered(meta)) {
            if (func_31045_h(world, x, y, z, orientation)) {
                _ = world.setBlockMetadata(x, y, z, orientation | 8);
                world.playNoteAt(x, y, z, 0, orientation);
            }
        } else if (!powered and isPowered(meta)) {
            _ = world.setBlockMetadata(x, y, z, orientation);
            world.playNoteAt(x, y, z, 1, orientation);
        }
    }
}

/// java: BlockPistonBase.func_31041_f(LWorld;IIII)Z
fn func_31041_f(world: *World, x: i32, y: i32, z: i32, orientation: i32) bool {
    if (orientation != 0 and world.isBlockIndirectlyProvidingPowerTo(x, y - 1, z, 0)) return true;
    if (orientation != 1 and world.isBlockIndirectlyProvidingPowerTo(x, y + 1, z, 1)) return true;
    if (orientation != 2 and world.isBlockIndirectlyProvidingPowerTo(x, y, z - 1, 2)) return true;
    if (orientation != 3 and world.isBlockIndirectlyProvidingPowerTo(x, y, z + 1, 3)) return true;
    if (orientation != 5 and world.isBlockIndirectlyProvidingPowerTo(x + 1, y, z, 5)) return true;
    if (orientation != 4 and world.isBlockIndirectlyProvidingPowerTo(x - 1, y, z, 4)) return true;
    if (world.isBlockIndirectlyProvidingPowerTo(x, y, z, 0)) return true;
    if (world.isBlockIndirectlyProvidingPowerTo(x, y + 2, z, 1)) return true;
    if (world.isBlockIndirectlyProvidingPowerTo(x, y + 1, z - 1, 2)) return true;
    if (world.isBlockIndirectlyProvidingPowerTo(x, y + 1, z + 1, 3)) return true;
    if (world.isBlockIndirectlyProvidingPowerTo(x - 1, y + 1, z, 4)) return true;
    return world.isBlockIndirectlyProvidingPowerTo(x + 1, y + 1, z, 5);
}

/// java: BlockPistonBase.playBlock(LWorld;IIIII)V
pub fn playBlock(self: *BlockPistonBase, world: *World, x_in: i32, y_in: i32, z_in: i32, side: i32, orientation: i32) void {
    var x = x_in;
    var y = y_in;
    var z = z_in;
    self.field_31048_b = true;
    if (side == 0) {
        if (self.func_31047_i(world, x, y, z, orientation)) {
            _ = world.setBlockMetadataWithNotify(x, y, z, orientation | 8);
            world.playSoundEffect(@as(f64, @floatFromInt(x)) + 0.5, @as(f64, @floatFromInt(y)) + 0.5, @as(f64, @floatFromInt(z)) + 0.5, "tile.piston.out", 0.5, world.rand.nextFloat() * 0.25 + 0.6);
        }
    } else if (side == 1) {
        const te = world.getBlockTileEntity(x + PistonBlockTextures.field_31056_b[@intCast(orientation)], y + PistonBlockTextures.field_31059_c[@intCast(orientation)], z + PistonBlockTextures.field_31058_d[@intCast(orientation)]);
        if (te != null and isTileEntityPiston(te.?)) {
            pistonTileRetract(te.?);
        }

        _ = world.setBlockAndMetadata(x, y, z, Blocks.id.pistonMoving, orientation);
        world.setBlockTileEntity(x, y, z, pistonMovingTileEntity(self.base.block_id, orientation, orientation, false, true));

        if (self.is_sticky) {
            const bx = x + PistonBlockTextures.field_31056_b[@intCast(orientation)] * 2;
            const by = y + PistonBlockTextures.field_31059_c[@intCast(orientation)] * 2;
            const bz = z + PistonBlockTextures.field_31058_d[@intCast(orientation)] * 2;
            var block_id = world.getBlockId(bx, by, bz);
            var block_meta = world.getBlockMetadata(bx, by, bz);
            var moved: bool = false;
            if (block_id == Blocks.id.pistonMoving) {
                const te2 = world.getBlockTileEntity(bx, by, bz);
                if (te2 != null and isTileEntityPiston(te2.?)) {
                    const piston = te2.?;
                    if (pistonTileOrientation(piston) == orientation and pistonTileIsMoving(piston)) {
                        pistonTileRetract(piston);
                        block_id = pistonTileStoredBlockId(piston);
                        block_meta = pistonTileStoredBlockMeta(piston);
                        moved = true;
                    }
                }
            }

            if (moved or block_id <= 0 or !canPushBlock(block_id, world, bx, by, bz, false) or (Block.blocksList[@intCast(block_id)].?.getMobilityFlag() != 0 and block_id != Blocks.id.pistonBase and block_id != Blocks.id.pistonStickyBase)) {
                if (!moved) {
                    self.field_31048_b = false;
                    _ = world.setBlockWithNotify(x + PistonBlockTextures.field_31056_b[@intCast(orientation)], y + PistonBlockTextures.field_31059_c[@intCast(orientation)], z + PistonBlockTextures.field_31058_d[@intCast(orientation)], 0);
                    self.field_31048_b = true;
                }
            } else {
                self.field_31048_b = false;
                _ = world.setBlockWithNotify(bx, by, bz, 0);
                self.field_31048_b = true;
                x += PistonBlockTextures.field_31056_b[@intCast(orientation)];
                y += PistonBlockTextures.field_31059_c[@intCast(orientation)];
                z += PistonBlockTextures.field_31058_d[@intCast(orientation)];
                _ = world.setBlockAndMetadata(x, y, z, Blocks.id.pistonMoving, block_meta);
                world.setBlockTileEntity(x, y, z, pistonMovingTileEntity(block_id, block_meta, orientation, false, false));
            }
        } else {
            self.field_31048_b = false;
            _ = world.setBlockWithNotify(x + PistonBlockTextures.field_31056_b[@intCast(orientation)], y + PistonBlockTextures.field_31059_c[@intCast(orientation)], z + PistonBlockTextures.field_31058_d[@intCast(orientation)], 0);
            self.field_31048_b = true;
        }

        world.playSoundEffect(@as(f64, @floatFromInt(x)) + 0.5, @as(f64, @floatFromInt(y)) + 0.5, @as(f64, @floatFromInt(z)) + 0.5, "tile.piston.in", 0.5, world.rand.nextFloat() * 0.15 + 0.6);
    }

    self.field_31048_b = false;
}

/// java: BlockPistonBase.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(self: *BlockPistonBase, access: IBlockAccess, x: i32, y: i32, z: i32) void {
    const meta = access.getBlockMetadata(x, y, z);
    if (isPowered(meta)) {
        switch (func_31044_d(meta)) {
            0 => self.base.setBlockBounds(0.0, 0.25, 0.0, 1.0, 1.0, 1.0),
            1 => self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 12.0 / 16.0, 1.0),
            2 => self.base.setBlockBounds(0.0, 0.0, 0.25, 1.0, 1.0, 1.0),
            3 => self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 12.0 / 16.0),
            4 => self.base.setBlockBounds(0.25, 0.0, 0.0, 1.0, 1.0, 1.0),
            5 => self.base.setBlockBounds(0.0, 0.0, 0.0, 12.0 / 16.0, 1.0, 1.0),
            else => {},
        }
    } else {
        self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 1.0);
    }
}

/// java: BlockPistonBase.setBlockBoundsForItemRender()V
pub fn setBlockBoundsForItemRender(self: *BlockPistonBase) void {
    self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 1.0);
}

/// java: BlockPistonBase.getCollidingBoundingBoxes(LWorld;IIILAxisAlignedBB;Ljava/util/ArrayList;)V
pub fn getCollidingBoundingBoxes(self: *BlockPistonBase, gpa: std.mem.Allocator, world: *World, x: i32, y: i32, z: i32, mask: *AxisAlignedBB, list: *std.ArrayList(*AxisAlignedBB)) void {
    self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 1.0);
    oop.super(BlockPistonBase, "getCollidingBoundingBoxes", self, .{ gpa, world, x, y, z, mask, list });
}

/// java: BlockPistonBase.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockPistonBase) bool {
    return false;
}

/// java: BlockPistonBase.func_31044_d(I)I
pub fn func_31044_d(meta: i32) i32 {
    return meta & 7;
}

/// java: BlockPistonBase.isPowered(I)Z
pub fn isPowered(meta: i32) bool {
    return (meta & 8) != 0;
}

/// java: BlockPistonBase.func_31039_c(LWorld;IIILEntityPlayer;)I
fn func_31039_c(_: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) i32 {
    if (MathHelper.abs(@as(f32, @floatCast(player.base.base.pos_x)) - @as(f32, @floatFromInt(x))) < 2.0 and MathHelper.abs(@as(f32, @floatCast(player.base.base.pos_z)) - @as(f32, @floatFromInt(z))) < 2.0) {
        // TODO(port: Entity.yOffset) Entity has no yOffset field yet; Java's default is 1.8F
        const eye_y = player.base.base.pos_y + 1.82 - 1.8;
        if (eye_y - @as(f64, @floatFromInt(y)) > 2.0) {
            return 1;
        }
        if (@as(f64, @floatFromInt(y)) - eye_y > 0.0) {
            return 0;
        }
    }

    const yaw_dir = MathHelper.floorDouble(@as(f64, @floatCast(@as(f32, player.base.base.rotation_yaw) * @as(f32, 4.0) / @as(f32, 360.0))) + 0.5) & 3;
    if (yaw_dir == 0) return 2;
    if (yaw_dir == 1) return 5;
    if (yaw_dir == 2) return 3;
    if (yaw_dir == 3) return 4;
    return 0;
}

/// java: BlockPistonBase.canPushBlock(ILWorld;IIIZ)Z
fn canPushBlock(block_id: i32, world: *World, x: i32, y: i32, z: i32, is_extending: bool) bool {
    if (block_id == Blocks.id.obsidian) return false;

    if (block_id != Blocks.id.pistonBase and block_id != Blocks.id.pistonStickyBase) {
        const block = Block.blocksList[@intCast(block_id)].?;
        if (block.getHardness() == -1.0) return false;
        if (block.getMobilityFlag() == 2) return false;
        if (!is_extending and block.getMobilityFlag() == 1) return false;
    } else if (isPowered(world.getBlockMetadata(x, y, z))) {
        return false;
    }

    return world.getBlockTileEntity(x, y, z) == null;
}

/// java: BlockPistonBase.func_31045_h(LWorld;IIII)Z
fn func_31045_h(world: *World, x: i32, y: i32, z: i32, orientation: i32) bool {
    var cx = x + PistonBlockTextures.field_31056_b[@intCast(orientation)];
    var cy = y + PistonBlockTextures.field_31059_c[@intCast(orientation)];
    var cz = z + PistonBlockTextures.field_31058_d[@intCast(orientation)];
    var count: i32 = 0;

    while (true) {
        if (count < 13) {
            if (cy <= 0 or cy >= 127) {
                return false;
            }

            const block_id = world.getBlockId(cx, cy, cz);
            if (block_id != 0) {
                if (!canPushBlock(block_id, world, cx, cy, cz, true)) {
                    return false;
                }

                if (Block.blocksList[@intCast(block_id)].?.getMobilityFlag() != 1) {
                    if (count == 12) {
                        return false;
                    }

                    cx += PistonBlockTextures.field_31056_b[@intCast(orientation)];
                    cy += PistonBlockTextures.field_31059_c[@intCast(orientation)];
                    cz += PistonBlockTextures.field_31058_d[@intCast(orientation)];
                    count += 1;
                    continue;
                }
            }
        }

        return true;
    }
}

/// java: BlockPistonBase.func_31047_i(LWorld;IIII)Z
fn func_31047_i(self: *BlockPistonBase, world: *World, x: i32, y: i32, z: i32, orientation: i32) bool {
    var cx = x + PistonBlockTextures.field_31056_b[@intCast(orientation)];
    var cy = y + PistonBlockTextures.field_31059_c[@intCast(orientation)];
    var cz = z + PistonBlockTextures.field_31058_d[@intCast(orientation)];
    var count: i32 = 0;

    while (true) {
        if (count < 13) {
            if (cy <= 0 or cy >= 127) {
                return false;
            }

            const block_id = world.getBlockId(cx, cy, cz);
            if (block_id != 0) {
                if (!canPushBlock(block_id, world, cx, cy, cz, true)) {
                    return false;
                }

                if (Block.blocksList[@intCast(block_id)].?.getMobilityFlag() != 1) {
                    if (count == 12) {
                        return false;
                    }

                    cx += PistonBlockTextures.field_31056_b[@intCast(orientation)];
                    cy += PistonBlockTextures.field_31059_c[@intCast(orientation)];
                    cz += PistonBlockTextures.field_31058_d[@intCast(orientation)];
                    count += 1;
                    continue;
                }

                Block.blocksList[@intCast(block_id)].?.dropBlockAsItem(world, cx, cy, cz, world.getBlockMetadata(cx, cy, cz));
                _ = world.setBlockWithNotify(cx, cy, cz, 0);
            }
        }

        while (cx != x or cy != y or cz != z) {
            const px = cx - PistonBlockTextures.field_31056_b[@intCast(orientation)];
            const py = cy - PistonBlockTextures.field_31059_c[@intCast(orientation)];
            const pz = cz - PistonBlockTextures.field_31058_d[@intCast(orientation)];
            const prev_id = world.getBlockId(px, py, pz);
            const prev_meta = world.getBlockMetadata(px, py, pz);
            if (prev_id == self.base.block_id and px == x and py == y and pz == z) {
                const meta = orientation | (if (self.is_sticky) @as(i32, 8) else 0);
                _ = world.setBlockAndMetadata(cx, cy, cz, Blocks.id.pistonMoving, meta);
                world.setBlockTileEntity(cx, cy, cz, pistonMovingTileEntity(Blocks.id.pistonExtension, meta, orientation, true, false));
            } else {
                _ = world.setBlockAndMetadata(cx, cy, cz, Blocks.id.pistonMoving, prev_meta);
                world.setBlockTileEntity(cx, cy, cz, pistonMovingTileEntity(prev_id, prev_meta, orientation, true, false));
            }

            cx = px;
            cy = py;
            cz = pz;
        }

        return true;
    }
}

// TODO(port: TileEntityPiston)
fn isTileEntityPiston(te: *TileEntity) bool {
    _ = te;
    @panic("TODO(port: TileEntityPiston)");
}

// TODO(port: TileEntityPiston)
fn pistonTileOrientation(te: *TileEntity) i32 {
    _ = te;
    @panic("TODO(port: TileEntityPiston)");
}

// TODO(port: TileEntityPiston)
fn pistonTileIsMoving(te: *TileEntity) bool {
    _ = te;
    @panic("TODO(port: TileEntityPiston)");
}

// TODO(port: TileEntityPiston)
fn pistonTileRetract(te: *TileEntity) void {
    _ = te;
    @panic("TODO(port: TileEntityPiston)");
}

// TODO(port: TileEntityPiston)
fn pistonTileStoredBlockId(te: *TileEntity) i32 {
    _ = te;
    @panic("TODO(port: TileEntityPiston)");
}

// TODO(port: TileEntityPiston)
fn pistonTileStoredBlockMeta(te: *TileEntity) i32 {
    _ = te;
    @panic("TODO(port: TileEntityPiston)");
}

// TODO(port: BlockPistonMoving)
fn pistonMovingTileEntity(block_id: i32, meta: i32, orientation: i32, extending: bool, sticky: bool) ?*TileEntity {
    _ = .{ block_id, meta, orientation, extending, sticky };
    @panic("TODO(port: BlockPistonMoving)");
}
