const std = @import("std");

const java = @import("java");
const oop = java.oop;

const EntityItem = @import("../entity/EntityItem.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const IInventory = @import("../item/IInventory.zig");
const InventoryLargeChest = @import("../item/InventoryLargeChest.zig");
const ItemStack = @import("../item/ItemStack.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const BlockContainer = @import("BlockContainer.zig");
const Material = @import("Material.zig");
const TileEntityChest = @import("TileEntityChest.zig");

const TileEntity = IBlockAccess.TileEntity;

const BlockChest = @This();

pub const Base = BlockContainer;

base: BlockContainer,
random: java.Random,

/// java: BlockChest.<init>(I)V
pub fn init(self: *BlockChest, kind: Block.Kind, id: i32) void {
    self.base.init(kind, id, Material.wood);
    // Java seeds this from the clock, so there is no particular sequence to match.
    self.random = .initUnseededOrZero();
    self.base.base.block_index_in_texture = 26;
}

/// java: BlockChest.getBlockTexture(LIBlockAccess;IIII)I
pub fn getBlockTexture(self: *BlockChest, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) i32 {
    const tex = self.base.base.block_index_in_texture;
    const block_id = self.base.base.block_id;
    if (face == 1) {
        return tex - 1;
    } else if (face == 0) {
        return tex - 1;
    } else {
        const north = access.getBlockId(x, y, z - 1);
        const south = access.getBlockId(x, y, z + 1);
        const west = access.getBlockId(x - 1, y, z);
        const east = access.getBlockId(x + 1, y, z);
        if (north != block_id and south != block_id) {
            if (west != block_id and east != block_id) {
                var front: i32 = 3;
                if (isOpaqueId(north) and !isOpaqueId(south)) {
                    front = 3;
                }

                if (isOpaqueId(south) and !isOpaqueId(north)) {
                    front = 2;
                }

                if (isOpaqueId(west) and !isOpaqueId(east)) {
                    front = 5;
                }

                if (isOpaqueId(east) and !isOpaqueId(west)) {
                    front = 4;
                }

                return if (face == front) tex + 1 else tex;
            } else if (face != 4 and face != 5) {
                var half: i32 = 0;
                if (west == block_id) {
                    half = -1;
                }

                const other_north = access.getBlockId(if (west == block_id) x - 1 else x + 1, y, z - 1);
                const other_south = access.getBlockId(if (west == block_id) x - 1 else x + 1, y, z + 1);
                if (face == 3) {
                    half = -1 - half;
                }

                var front: i32 = 3;
                if ((isOpaqueId(north) or isOpaqueId(other_north)) and !isOpaqueId(south) and !isOpaqueId(other_south)) {
                    front = 3;
                }

                if ((isOpaqueId(south) or isOpaqueId(other_south)) and !isOpaqueId(north) and !isOpaqueId(other_north)) {
                    front = 2;
                }

                return (if (face == front) tex + 16 else tex + 32) + half;
            } else {
                return tex;
            }
        } else if (face != 2 and face != 3) {
            var half: i32 = 0;
            if (north == block_id) {
                half = -1;
            }

            const other_west = access.getBlockId(x - 1, y, if (north == block_id) z - 1 else z + 1);
            const other_east = access.getBlockId(x + 1, y, if (north == block_id) z - 1 else z + 1);
            if (face == 4) {
                half = -1 - half;
            }

            var front: i32 = 5;
            if ((isOpaqueId(west) or isOpaqueId(other_west)) and !isOpaqueId(east) and !isOpaqueId(other_east)) {
                front = 5;
            }

            if ((isOpaqueId(east) or isOpaqueId(other_east)) and !isOpaqueId(west) and !isOpaqueId(other_west)) {
                front = 4;
            }

            return (if (face == front) tex + 16 else tex + 32) + half;
        } else {
            return tex;
        }
    }
}

fn isOpaqueId(id: i32) bool {
    return Block.opaqueCubeLookup[@intCast(id)];
}

/// java: BlockChest.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockChest, face: i32) i32 {
    const tex = self.base.base.block_index_in_texture;
    return if (face == 1) tex - 1 else if (face == 0) tex - 1 else if (face == 3) tex + 1 else tex;
}

/// java: BlockChest.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(self: *BlockChest, world: *World, x: i32, y: i32, z: i32) bool {
    const block_id = self.base.base.block_id;
    var neighbors: i32 = 0;
    if (world.getBlockId(x - 1, y, z) == block_id) {
        neighbors += 1;
    }

    if (world.getBlockId(x + 1, y, z) == block_id) {
        neighbors += 1;
    }

    if (world.getBlockId(x, y, z - 1) == block_id) {
        neighbors += 1;
    }

    if (world.getBlockId(x, y, z + 1) == block_id) {
        neighbors += 1;
    }

    return if (neighbors > 1) false else (if (self.isThereANeighborChest(world, x - 1, y, z)) false else (if (self.isThereANeighborChest(world, x + 1, y, z)) false else (if (self.isThereANeighborChest(world, x, y, z - 1)) false else !self.isThereANeighborChest(world, x, y, z + 1))));
}

/// java: BlockChest.isThereANeighborChest(LWorld;III)Z
fn isThereANeighborChest(self: *BlockChest, world: *World, x: i32, y: i32, z: i32) bool {
    const block_id = self.base.base.block_id;
    return if (world.getBlockId(x, y, z) != block_id) false else (if (world.getBlockId(x - 1, y, z) == block_id) true else (if (world.getBlockId(x + 1, y, z) == block_id) true else (if (world.getBlockId(x, y, z - 1) == block_id) true else world.getBlockId(x, y, z + 1) == block_id)));
}

/// java: BlockChest.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(self: *BlockChest, world: *World, x: i32, y: i32, z: i32) void {
    const tile = oop.cast(TileEntityChest, world.getBlockTileEntity(x, y, z).?);

    var slot: i32 = 0;
    while (slot < tile.getSizeInventory()) : (slot += 1) {
        if (tile.getStackInSlot(slot)) |stack| {
            const dx = self.random.nextFloat() * 0.8 + 0.1;
            const dy = self.random.nextFloat() * 0.8 + 0.1;
            const dz = self.random.nextFloat() * 0.8 + 0.1;

            while (stack.stack_size > 0) {
                var count = self.random.nextIntBound(21) + 10;
                if (count > stack.stack_size) {
                    count = stack.stack_size;
                }

                stack.stack_size -%= count;
                const item = EntityItem.create(world, @as(f64, @as(f32, @floatFromInt(x)) + dx), @as(f64, @as(f32, @floatFromInt(y)) + dy), @as(f64, @as(f32, @floatFromInt(z)) + dz), ItemStack.init(stack.item_id, count, stack.getItemDamage()));
                const speed: f32 = 0.05;
                item.base.motion_x = @as(f64, @as(f32, @floatCast(self.random.nextGaussian())) * speed);
                item.base.motion_y = @as(f64, @as(f32, @floatCast(self.random.nextGaussian())) * speed + 0.2);
                item.base.motion_z = @as(f64, @as(f32, @floatCast(self.random.nextGaussian())) * speed);
                _ = world.entityJoinedWorld(&item.base);
            }
        }
    }

    oop.super(BlockChest, "onBlockRemoval", self, .{ world, x, y, z });
}

/// java: BlockChest.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(self: *BlockChest, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) bool {
    const block_id = self.base.base.block_id;
    var inventory = chestAt(world, x, y, z);
    if (world.isBlockNormalCube(x, y + 1, z)) {
        return true;
    } else if (world.getBlockId(x - 1, y, z) == block_id and world.isBlockNormalCube(x - 1, y + 1, z)) {
        return true;
    } else if (world.getBlockId(x + 1, y, z) == block_id and world.isBlockNormalCube(x + 1, y + 1, z)) {
        return true;
    } else if (world.getBlockId(x, y, z - 1) == block_id and world.isBlockNormalCube(x, y + 1, z - 1)) {
        return true;
    } else if (world.getBlockId(x, y, z + 1) == block_id and world.isBlockNormalCube(x, y + 1, z + 1)) {
        return true;
    } else {
        if (world.getBlockId(x - 1, y, z) == block_id) {
            inventory = largeChest(world.gpa, "Large chest", chestAt(world, x - 1, y, z), inventory);
        }

        if (world.getBlockId(x + 1, y, z) == block_id) {
            inventory = largeChest(world.gpa, "Large chest", inventory, chestAt(world, x + 1, y, z));
        }

        if (world.getBlockId(x, y, z - 1) == block_id) {
            inventory = largeChest(world.gpa, "Large chest", chestAt(world, x, y, z - 1), inventory);
        }

        if (world.getBlockId(x, y, z + 1) == block_id) {
            inventory = largeChest(world.gpa, "Large chest", inventory, chestAt(world, x, y, z + 1));
        }

        if (world.isMultiplayerWorld()) {
            return true;
        } else {
            oop.virtual(EntityPlayer, "displayGUIChest", player, .{inventory});
            return true;
        }
    }
}

// Null like Java's cast of a missing tile entity, which only fails once it is used.
fn chestAt(world: *World, x: i32, y: i32, z: i32) ?IInventory {
    const tile = world.getBlockTileEntity(x, y, z) orelse return null;
    return IInventory.from(TileEntityChest, oop.cast(TileEntityChest, tile));
}

// Java leaves the large chest to the garbage collector; here it lives as long as the world's allocator.
fn largeChest(gpa: std.mem.Allocator, name: []const u8, upper: ?IInventory, lower: ?IInventory) ?IInventory {
    const chest = gpa.create(InventoryLargeChest) catch @panic("OOM");
    chest.* = .init(name, upper, lower);
    return IInventory.from(InventoryLargeChest, chest);
}

/// java: BlockChest.getBlockEntity()LTileEntity;
pub fn getBlockEntity(_: *BlockChest) ?*TileEntity {
    const tile = TileEntityChest.init(std.heap.smp_allocator) catch @panic("OOM");
    return &tile.base;
}
