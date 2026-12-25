const java = @import("java");
const oop = java.oop;

const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const BlockPortal = @import("BlockPortal.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockFire = @This();

pub const Base = Block;

base: Block,
chance_to_encourage_fire: [256]i32 = @splat(0),
ability_to_catch_fire: [256]i32 = @splat(0),

/// java: BlockFire.<init>(II)V
pub fn init(self: *BlockFire, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.fire);
    _ = self.base.setTickOnLoad(true);
}

/// java: BlockFire.initializeBlock()V
pub fn initializeBlock(self: *BlockFire) void {
    self.setBurnRate(Blocks.id.planks, 5, 20);
    self.setBurnRate(Blocks.id.fence, 5, 20);
    self.setBurnRate(Blocks.id.stairCompactPlanks, 5, 20);
    self.setBurnRate(Blocks.id.wood, 5, 5);
    self.setBurnRate(Blocks.id.leaves, 30, 60);
    self.setBurnRate(Blocks.id.bookShelf, 30, 20);
    self.setBurnRate(Blocks.id.tnt, 15, 100);
    self.setBurnRate(Blocks.id.tallGrass, 60, 100);
    self.setBurnRate(Blocks.id.cloth, 30, 60);
}

/// java: BlockFire.setBurnRate(III)V
fn setBurnRate(self: *BlockFire, id: i32, chance: i32, ability: i32) void {
    self.chance_to_encourage_fire[@intCast(id)] = chance;
    self.ability_to_catch_fire[@intCast(id)] = ability;
}

/// java: BlockFire.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockFire, _: *World, _: i32, _: i32, _: i32) ?*AxisAlignedBB {
    return null;
}

/// java: BlockFire.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockFire) bool {
    return false;
}

/// java: BlockFire.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockFire) bool {
    return false;
}

/// java: BlockFire.getRenderType()I
pub fn getRenderType(_: *BlockFire) i32 {
    return 3;
}

/// java: BlockFire.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockFire, _: *java.Random) i32 {
    return 0;
}

/// java: BlockFire.tickRate()I
pub fn tickRate(_: *BlockFire) i32 {
    return 40;
}

/// java: BlockFire.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockFire, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    const is_netherrack = world.getBlockId(x, y - 1, z) == Blocks.id.netherrack;
    if (!self.canPlaceBlockAt(world, x, y, z)) {
        _ = world.setBlockWithNotify(x, y, z, 0);
    }

    if (is_netherrack or !world.isRaining() or (!world.canBlockBeRainedOn(x, y, z) and !world.canBlockBeRainedOn(x - 1, y, z) and !world.canBlockBeRainedOn(x + 1, y, z) and !world.canBlockBeRainedOn(x, y, z - 1) and !world.canBlockBeRainedOn(x, y, z + 1))) {
        const meta = world.getBlockMetadata(x, y, z);
        if (meta < 15) {
            _ = world.setBlockMetadata(x, y, z, meta + @divTrunc(rand.nextIntBound(3), 2));
        }

        world.scheduleBlockUpdate(x, y, z, self.base.block_id, self.tickRate());
        if (!is_netherrack and !self.anyNeighborCanCatchFire(world, x, y, z)) {
            if (!world.isBlockNormalCube(x, y - 1, z) or meta > 3) {
                _ = world.setBlockWithNotify(x, y, z, 0);
            }
        } else if (!is_netherrack and !self.canBlockCatchFire(world.blockAccess(), x, y - 1, z) and meta == 15 and rand.nextIntBound(4) == 0) {
            _ = world.setBlockWithNotify(x, y, z, 0);
        } else {
            self.tryToCatchBlockOnFire(world, x + 1, y, z, 300, rand, meta);
            self.tryToCatchBlockOnFire(world, x - 1, y, z, 300, rand, meta);
            self.tryToCatchBlockOnFire(world, x, y - 1, z, 250, rand, meta);
            self.tryToCatchBlockOnFire(world, x, y + 1, z, 250, rand, meta);
            self.tryToCatchBlockOnFire(world, x, y, z - 1, 300, rand, meta);
            self.tryToCatchBlockOnFire(world, x, y, z + 1, 300, rand, meta);

            var dx: i32 = x - 1;
            while (dx <= x + 1) : (dx += 1) {
                var dz: i32 = z - 1;
                while (dz <= z + 1) : (dz += 1) {
                    var dy: i32 = y - 1;
                    while (dy <= y + 4) : (dy += 1) {
                        if (dx != x or dy != y or dz != z) {
                            var chance: i32 = 100;
                            if (dy > y + 1) {
                                chance += (dy - (y + 1)) * 100;
                            }

                            const neighbor_chance = self.getChanceOfNeighborsEncouragingFire(world, dx, dy, dz);
                            if (neighbor_chance > 0) {
                                const spread_chance = @divTrunc(neighbor_chance + 40, meta + 30);
                                // `z` and not `dz`, as the original.
                                if (spread_chance > 0 and rand.nextIntBound(chance) <= spread_chance and (!world.isRaining() or !world.canBlockBeRainedOn(dx, dy, dz)) and !world.canBlockBeRainedOn(dx - 1, dy, z) and !world.canBlockBeRainedOn(dx + 1, dy, dz) and !world.canBlockBeRainedOn(dx, dy, dz - 1) and !world.canBlockBeRainedOn(dx, dy, dz + 1)) {
                                    var new_meta = meta + @divTrunc(rand.nextIntBound(5), 4);
                                    if (new_meta > 15) {
                                        new_meta = 15;
                                    }

                                    _ = world.setBlockAndMetadataWithNotify(dx, dy, dz, self.base.block_id, new_meta);
                                }
                            }
                        }
                    }
                }
            }
        }
    } else {
        _ = world.setBlockWithNotify(x, y, z, 0);
    }
}

/// java: BlockFire.tryToCatchBlockOnFire(LWorld;IIIILjava/util/Random;I)V
fn tryToCatchBlockOnFire(self: *BlockFire, world: *World, x: i32, y: i32, z: i32, catch_chance: i32, rand: *java.Random, meta: i32) void {
    const block_id = world.getBlockId(x, y, z);
    const ability = self.ability_to_catch_fire[@intCast(block_id)];
    if (rand.nextIntBound(catch_chance) < ability) {
        const is_tnt = block_id == Blocks.id.tnt;
        if (rand.nextIntBound(meta + 10) < 5 and !world.canBlockBeRainedOn(x, y, z)) {
            var new_meta = meta + @divTrunc(rand.nextIntBound(5), 4);
            if (new_meta > 15) {
                new_meta = 15;
            }

            _ = world.setBlockAndMetadataWithNotify(x, y, z, self.base.block_id, new_meta);
        } else {
            _ = world.setBlockWithNotify(x, y, z, 0);
        }

        if (is_tnt) {
            oop.virtual(Block, "onBlockDestroyedByPlayer", Block.blocksList[Blocks.id.tnt].?, .{ world, x, y, z, 1 });
        }
    }
}

/// java: BlockFire.func_263_h(LWorld;III)Z
fn anyNeighborCanCatchFire(self: *BlockFire, world: *World, x: i32, y: i32, z: i32) bool {
    const access = world.blockAccess();
    return self.canBlockCatchFire(access, x + 1, y, z) or
        self.canBlockCatchFire(access, x - 1, y, z) or
        self.canBlockCatchFire(access, x, y - 1, z) or
        self.canBlockCatchFire(access, x, y + 1, z) or
        self.canBlockCatchFire(access, x, y, z - 1) or
        self.canBlockCatchFire(access, x, y, z + 1);
}

/// java: BlockFire.getChanceOfNeighborsEncouragingFire(LWorld;III)I
fn getChanceOfNeighborsEncouragingFire(self: *BlockFire, world: *World, x: i32, y: i32, z: i32) i32 {
    if (!world.isAirBlock(x, y, z)) {
        return 0;
    } else {
        var chance: i32 = 0;
        chance = self.getChanceToEncourageFire(world, x + 1, y, z, chance);
        chance = self.getChanceToEncourageFire(world, x - 1, y, z, chance);
        chance = self.getChanceToEncourageFire(world, x, y - 1, z, chance);
        chance = self.getChanceToEncourageFire(world, x, y + 1, z, chance);
        chance = self.getChanceToEncourageFire(world, x, y, z - 1, chance);
        chance = self.getChanceToEncourageFire(world, x, y, z + 1, chance);
        return chance;
    }
}

/// java: BlockFire.isCollidable()Z
pub fn isCollidable(_: *BlockFire) bool {
    return false;
}

/// java: BlockFire.canBlockCatchFire(LIBlockAccess;III)Z
pub fn canBlockCatchFire(self: *BlockFire, access: IBlockAccess, x: i32, y: i32, z: i32) bool {
    return self.chance_to_encourage_fire[@intCast(access.getBlockId(x, y, z))] > 0;
}

/// java: BlockFire.getChanceToEncourageFire(LWorld;IIII)I
pub fn getChanceToEncourageFire(self: *BlockFire, world: *World, x: i32, y: i32, z: i32, current: i32) i32 {
    const chance = self.chance_to_encourage_fire[@intCast(world.getBlockId(x, y, z))];
    return if (chance > current) chance else current;
}

/// java: BlockFire.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(self: *BlockFire, world: *World, x: i32, y: i32, z: i32) bool {
    return world.isBlockNormalCube(x, y - 1, z) or self.anyNeighborCanCatchFire(world, x, y, z);
}

/// java: BlockFire.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockFire, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    if (!world.isBlockNormalCube(x, y - 1, z) and !self.anyNeighborCanCatchFire(world, x, y, z)) {
        _ = world.setBlockWithNotify(x, y, z, 0);
    }
}

/// java: BlockFire.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockFire, world: *World, x: i32, y: i32, z: i32) void {
    if (world.getBlockId(x, y - 1, z) != Blocks.id.obsidian or !oop.cast(BlockPortal, Block.blocksList[Blocks.id.portal].?).tryToCreatePortal(world, x, y, z)) {
        if (!world.isBlockNormalCube(x, y - 1, z) and !self.anyNeighborCanCatchFire(world, x, y, z)) {
            _ = world.setBlockWithNotify(x, y, z, 0);
        } else {
            world.scheduleBlockUpdate(x, y, z, self.base.block_id, self.tickRate());
        }
    }
}

/// java: BlockFire.randomDisplayTick(LWorld;IIILjava/util/Random;)V
pub fn randomDisplayTick(self: *BlockFire, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    if (rand.nextIntBound(24) == 0) {
        world.playSoundEffect(
            @as(f64, @as(f32, @floatFromInt(x)) + 0.5),
            @as(f64, @as(f32, @floatFromInt(y)) + 0.5),
            @as(f64, @as(f32, @floatFromInt(z)) + 0.5),
            "fire.fire",
            @as(f32, 1.0) + rand.nextFloat(),
            rand.nextFloat() * @as(f32, 0.7) + @as(f32, 0.3),
        );
    }

    // the Java calls this on Block.fire, which is this very instance here
    const access = world.blockAccess();
    if (!world.isBlockNormalCube(x, y - 1, z) and !self.canBlockCatchFire(access, x, y - 1, z)) {
        if (self.canBlockCatchFire(access, x - 1, y, z)) {
            var i: i32 = 0;
            while (i < 2) : (i += 1) {
                const px: f32 = @as(f32, @floatFromInt(x)) + rand.nextFloat() * @as(f32, 0.1);
                const py: f32 = @as(f32, @floatFromInt(y)) + rand.nextFloat();
                const pz: f32 = @as(f32, @floatFromInt(z)) + rand.nextFloat();
                world.spawnParticle("largesmoke", @as(f64, px), @as(f64, py), @as(f64, pz), 0.0, 0.0, 0.0);
            }
        }

        if (self.canBlockCatchFire(access, x + 1, y, z)) {
            var i: i32 = 0;
            while (i < 2) : (i += 1) {
                const px: f32 = @as(f32, @floatFromInt(x + 1)) - rand.nextFloat() * @as(f32, 0.1);
                const py: f32 = @as(f32, @floatFromInt(y)) + rand.nextFloat();
                const pz: f32 = @as(f32, @floatFromInt(z)) + rand.nextFloat();
                world.spawnParticle("largesmoke", @as(f64, px), @as(f64, py), @as(f64, pz), 0.0, 0.0, 0.0);
            }
        }

        if (self.canBlockCatchFire(access, x, y, z - 1)) {
            var i: i32 = 0;
            while (i < 2) : (i += 1) {
                const px: f32 = @as(f32, @floatFromInt(x)) + rand.nextFloat();
                const py: f32 = @as(f32, @floatFromInt(y)) + rand.nextFloat();
                const pz: f32 = @as(f32, @floatFromInt(z)) + rand.nextFloat() * @as(f32, 0.1);
                world.spawnParticle("largesmoke", @as(f64, px), @as(f64, py), @as(f64, pz), 0.0, 0.0, 0.0);
            }
        }

        if (self.canBlockCatchFire(access, x, y, z + 1)) {
            var i: i32 = 0;
            while (i < 2) : (i += 1) {
                const px: f32 = @as(f32, @floatFromInt(x)) + rand.nextFloat();
                const py: f32 = @as(f32, @floatFromInt(y)) + rand.nextFloat();
                const pz: f32 = @as(f32, @floatFromInt(z + 1)) - rand.nextFloat() * @as(f32, 0.1);
                world.spawnParticle("largesmoke", @as(f64, px), @as(f64, py), @as(f64, pz), 0.0, 0.0, 0.0);
            }
        }

        if (self.canBlockCatchFire(access, x, y + 1, z)) {
            var i: i32 = 0;
            while (i < 2) : (i += 1) {
                const px: f32 = @as(f32, @floatFromInt(x)) + rand.nextFloat();
                const py: f32 = @as(f32, @floatFromInt(y + 1)) - rand.nextFloat() * @as(f32, 0.1);
                const pz: f32 = @as(f32, @floatFromInt(z)) + rand.nextFloat();
                world.spawnParticle("largesmoke", @as(f64, px), @as(f64, py), @as(f64, pz), 0.0, 0.0, 0.0);
            }
        }
    } else {
        var i: i32 = 0;
        while (i < 3) : (i += 1) {
            const px: f32 = @as(f32, @floatFromInt(x)) + rand.nextFloat();
            const py: f32 = @as(f32, @floatFromInt(y)) + rand.nextFloat() * @as(f32, 0.5) + @as(f32, 0.5);
            const pz: f32 = @as(f32, @floatFromInt(z)) + rand.nextFloat();
            world.spawnParticle("largesmoke", @as(f64, px), @as(f64, py), @as(f64, pz), 0.0, 0.0, 0.0);
        }
    }
}
