const std = @import("std");

const java = @import("java");
const oop = java.oop;

const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const BlockContainer = @import("BlockContainer.zig");
const Block = @import("Block.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const Items = @import("../item/Items.zig");
const Material = @import("Material.zig");
const TileEntitySign = @import("TileEntitySign.zig");
const World = @import("../world/World.zig");

const BlockSign = @This();

pub const Base = BlockContainer;

base: BlockContainer,
is_freestanding: bool = false,

/// java: BlockSign.<init>(ILjava/lang/Class;Z)V (the Class argument is not portable, see getBlockEntity)
pub fn init(self: *BlockSign, kind: Block.Kind, id: i32, is_freestanding: bool) void {
    self.base.init(kind, id, Material.wood);
    self.is_freestanding = is_freestanding;
    self.base.base.block_index_in_texture = 4;
    const var4: f32 = 0.25;
    const var5: f32 = 1.0;
    self.base.base.setBlockBounds(0.5 - var4, 0.0, 0.5 - var4, 0.5 + var4, var5, 0.5 + var4);
}

/// java: BlockSign.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockSign, _: *World, _: i32, _: i32, _: i32) ?*AxisAlignedBB {
    return null;
}

/// java: BlockSign.getSelectedBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getSelectedBoundingBoxFromPool(self: *BlockSign, world: *World, x: i32, y: i32, z: i32) *AxisAlignedBB {
    oop.virtual(BlockSign, "setBlockBoundsBasedOnState", self, .{ world.blockAccess(), x, y, z });
    return oop.super(BlockSign, "getSelectedBoundingBoxFromPool", self, .{ world, x, y, z });
}

/// java: BlockSign.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(self: *BlockSign, access: IBlockAccess, x: i32, y: i32, z: i32) void {
    if (!self.is_freestanding) {
        const var5 = access.getBlockMetadata(x, y, z);
        const var6: f32 = 9.0 / 32.0;
        const var7: f32 = 25.0 / 32.0;
        const var8: f32 = 0.0;
        const var9: f32 = 1.0;
        const var10: f32 = 2.0 / 16.0;
        self.base.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 1.0);
        if (var5 == 2) {
            self.base.base.setBlockBounds(var8, var6, 1.0 - var10, var9, var7, 1.0);
        }

        if (var5 == 3) {
            self.base.base.setBlockBounds(var8, var6, 0.0, var9, var7, var10);
        }

        if (var5 == 4) {
            self.base.base.setBlockBounds(1.0 - var10, var6, var8, 1.0, var7, var9);
        }

        if (var5 == 5) {
            self.base.base.setBlockBounds(0.0, var6, var8, var10, var7, var9);
        }
    }
}

/// java: BlockSign.getRenderType()I
pub fn getRenderType(_: *BlockSign) i32 {
    return -1;
}

/// java: BlockSign.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockSign) bool {
    return false;
}

/// java: BlockSign.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockSign) bool {
    return false;
}

// Both signs are built with TileEntitySign.class.
/// java: BlockSign.getBlockEntity()LTileEntity;
pub fn getBlockEntity(_: *BlockSign) ?*BlockContainer.TileEntity {
    const tile = TileEntitySign.init(std.heap.smp_allocator) catch @panic("OOM");
    return &tile.base;
}

/// java: BlockSign.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockSign, _: i32, _: *java.Random) i32 {
    return Items.id.sign;
}

/// java: BlockSign.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockSign, world: *World, x: i32, y: i32, z: i32, neighbor_id: i32) void {
    var var6: bool = false;
    if (self.is_freestanding) {
        if (!oop.virtual(Material, "isSolid", world.getBlockMaterial(x, y - 1, z), .{})) {
            var6 = true;
        }
    } else {
        const var7 = world.getBlockMetadata(x, y, z);
        var6 = true;
        if (var7 == 2 and oop.virtual(Material, "isSolid", world.getBlockMaterial(x, y, z + 1), .{})) {
            var6 = false;
        }

        if (var7 == 3 and oop.virtual(Material, "isSolid", world.getBlockMaterial(x, y, z - 1), .{})) {
            var6 = false;
        }

        if (var7 == 4 and oop.virtual(Material, "isSolid", world.getBlockMaterial(x + 1, y, z), .{})) {
            var6 = false;
        }

        if (var7 == 5 and oop.virtual(Material, "isSolid", world.getBlockMaterial(x - 1, y, z), .{})) {
            var6 = false;
        }
    }

    if (var6) {
        self.base.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
        _ = world.setBlockWithNotify(x, y, z, 0);
    }

    oop.super(BlockSign, "onNeighborBlockChange", self, .{ world, x, y, z, neighbor_id });
}
