const std = @import("std");

const java = @import("java");

const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Items = @import("../item/Items.zig");
const StatList = @import("../stats/StatList.zig");
const ColorizerFoliage = @import("../world/ColorizerFoliage.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const BlockLeavesBase = @import("BlockLeavesBase.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const oop = java.oop;

const BlockLeaves = @This();

pub const Base = BlockLeavesBase;

base: BlockLeavesBase,
base_index_in_png: i32,
adjacent_tree_blocks: ?*[32 * 32 * 32]i32,

/// java: BlockLeaves.<init>(II)V
pub fn init(self: *BlockLeaves, kind: Block.Kind, id: i32, texture: i32) void {
    self.adjacent_tree_blocks = null;
    // The Block constructor calls isOpaqueCube(), which reads the field before it is assigned.
    self.base.graphics_level = false;
    self.base.init(kind, id, texture, Material.leaves, false);
    self.base_index_in_png = texture;
    _ = self.base.base.setTickOnLoad(true);
}

/// java: BlockLeaves.getRenderColor(I)I
pub fn getRenderColor(_: *BlockLeaves, meta: i32) i32 {
    return if ((meta & 1) == 1) ColorizerFoliage.getFoliageColorPine() else if ((meta & 2) == 2) ColorizerFoliage.getFoliageColorBirch() else ColorizerFoliage.func_31073_c();
}

/// java: BlockLeaves.colorMultiplier(LIBlockAccess;III)I
pub fn colorMultiplier(_: *BlockLeaves, access: IBlockAccess, x: i32, y: i32, z: i32) i32 {
    const meta = access.getBlockMetadata(x, y, z);
    if ((meta & 1) == 1) {
        return ColorizerFoliage.getFoliageColorPine();
    } else if ((meta & 2) == 2) {
        return ColorizerFoliage.getFoliageColorBirch();
    } else {
        _ = oop.virtual(IBlockAccess.WorldChunkManager, "getBiomes", access.getWorldChunkManager(), .{ x, z, 1, 1 });
        const temperature = access.getWorldChunkManager().temperature[0];
        const humidity = access.getWorldChunkManager().humidity[0];
        return ColorizerFoliage.getFoliageColor(temperature, humidity);
    }
}

/// java: BlockLeaves.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(_: *BlockLeaves, world: *World, x: i32, y: i32, z: i32) void {
    const radius: i32 = 1;
    const range: i32 = radius + 1;
    if (world.checkChunksExist(x -% range, y -% range, z -% range, x +% range, y +% range, z +% range)) {
        var dx: i32 = -radius;
        while (dx <= radius) : (dx += 1) {
            var dy: i32 = -radius;
            while (dy <= radius) : (dy += 1) {
                var dz: i32 = -radius;
                while (dz <= radius) : (dz += 1) {
                    const id = world.getBlockId(x +% dx, y +% dy, z +% dz);
                    if (id == Blocks.id.leaves) {
                        const meta = world.getBlockMetadata(x +% dx, y +% dy, z +% dz);
                        _ = world.setBlockMetadata(x +% dx, y +% dy, z +% dz, meta | 8);
                    }
                }
            }
        }
    }
}

/// java: BlockLeaves.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockLeaves, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    if (!world.isMultiplayerWorld()) {
        const meta = world.getBlockMetadata(x, y, z);
        if ((meta & 8) != 0) {
            const reach: i32 = 4;
            const range: i32 = reach + 1;
            const size: i32 = 32;
            const area: i32 = size * size;
            const half: i32 = size / 2;
            if (self.adjacent_tree_blocks == null) {
                const blocks = std.heap.smp_allocator.create([32 * 32 * 32]i32) catch @panic("OOM");
                blocks.* = @splat(0);
                self.adjacent_tree_blocks = blocks;
            }
            const tree = self.adjacent_tree_blocks.?;

            if (world.checkChunksExist(x -% range, y -% range, z -% range, x +% range, y +% range, z +% range)) {
                var dx: i32 = -reach;
                while (dx <= reach) : (dx += 1) {
                    var dy: i32 = -reach;
                    while (dy <= reach) : (dy += 1) {
                        var dz: i32 = -reach;
                        while (dz <= reach) : (dz += 1) {
                            const id = world.getBlockId(x +% dx, y +% dy, z +% dz);
                            const cell: usize = @intCast((dx + half) * area + (dy + half) * size + dz + half);
                            if (id == Blocks.id.wood) {
                                tree[cell] = 0;
                            } else if (id == Blocks.id.leaves) {
                                tree[cell] = -2;
                            } else {
                                tree[cell] = -1;
                            }
                        }
                    }
                }

                var distance: i32 = 1;
                while (distance <= 4) : (distance += 1) {
                    var i: i32 = -reach;
                    while (i <= reach) : (i += 1) {
                        var j: i32 = -reach;
                        while (j <= reach) : (j += 1) {
                            var k: i32 = -reach;
                            while (k <= reach) : (k += 1) {
                                if (tree[@intCast((i + half) * area + (j + half) * size + k + half)] == distance - 1) {
                                    if (tree[@intCast((i + half - 1) * area + (j + half) * size + k + half)] == -2) {
                                        tree[@intCast((i + half - 1) * area + (j + half) * size + k + half)] = distance;
                                    }

                                    if (tree[@intCast((i + half + 1) * area + (j + half) * size + k + half)] == -2) {
                                        tree[@intCast((i + half + 1) * area + (j + half) * size + k + half)] = distance;
                                    }

                                    if (tree[@intCast((i + half) * area + (j + half - 1) * size + k + half)] == -2) {
                                        tree[@intCast((i + half) * area + (j + half - 1) * size + k + half)] = distance;
                                    }

                                    if (tree[@intCast((i + half) * area + (j + half + 1) * size + k + half)] == -2) {
                                        tree[@intCast((i + half) * area + (j + half + 1) * size + k + half)] = distance;
                                    }

                                    if (tree[@intCast((i + half) * area + (j + half) * size + (k + half - 1))] == -2) {
                                        tree[@intCast((i + half) * area + (j + half) * size + (k + half - 1))] = distance;
                                    }

                                    if (tree[@intCast((i + half) * area + (j + half) * size + k + half + 1)] == -2) {
                                        tree[@intCast((i + half) * area + (j + half) * size + k + half + 1)] = distance;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            const nearest = tree[@intCast(half * area + half * size + half)];
            if (nearest >= 0) {
                _ = world.setBlockMetadata(x, y, z, meta & -9);
            } else {
                self.removeLeaves(world, x, y, z);
            }
        }
    }
}

/// java: BlockLeaves.removeLeaves(LWorld;III)V
fn removeLeaves(self: *BlockLeaves, world: *World, x: i32, y: i32, z: i32) void {
    self.base.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
    _ = world.setBlockWithNotify(x, y, z, 0);
}

/// java: BlockLeaves.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockLeaves, rand: *java.Random) i32 {
    return if (rand.nextIntBound(20) == 0) 1 else 0;
}

/// java: BlockLeaves.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockLeaves, _: i32, _: *java.Random) i32 {
    return Blocks.id.sapling;
}

/// java: BlockLeaves.harvestBlock(LWorld;LEntityPlayer;IIII)V
pub fn harvestBlock(self: *BlockLeaves, world: *World, player: *EntityPlayer, x: i32, y: i32, z: i32, meta: i32) void {
    if (!world.isMultiplayerWorld() and player.getCurrentEquippedItem() != null and player.getCurrentEquippedItem().?.item_id == Items.id.shears) {
        oop.virtual(EntityPlayer, "addStat", player, .{ StatList.mineBlockStatArray[@intCast(self.base.base.block_id)], 1 });
        self.base.base.dropBlockAsItem_do(world, x, y, z, .init(Blocks.id.leaves, 1, meta & 3));
    } else {
        oop.super(BlockLeaves, "harvestBlock", self, .{ world, player, x, y, z, meta });
    }
}

/// java: BlockLeaves.damageDropped(I)I
pub fn damageDropped(_: *BlockLeaves, meta: i32) i32 {
    return meta & 3;
}

/// java: BlockLeaves.isOpaqueCube()Z
pub fn isOpaqueCube(self: *BlockLeaves) bool {
    return !self.base.graphics_level;
}

/// java: BlockLeaves.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockLeaves, _: i32, meta: i32) i32 {
    return if ((meta & 3) == 1) self.base.base.block_index_in_texture +% 80 else self.base.base.block_index_in_texture;
}

/// java: BlockLeaves.setGraphicsLevel(Z)V (client only)
pub fn setGraphicsLevel(self: *BlockLeaves, fancy: bool) void {
    self.base.graphics_level = fancy;
    self.base.base.block_index_in_texture = self.base_index_in_png +% @as(i32, if (fancy) 0 else 1);
}

/// java: BlockLeaves.onEntityWalking(LWorld;IIILEntity;)V
pub fn onEntityWalking(self: *BlockLeaves, world: *World, x: i32, y: i32, z: i32, entity: *Entity) void {
    oop.super(BlockLeaves, "onEntityWalking", self, .{ world, x, y, z, entity });
}
