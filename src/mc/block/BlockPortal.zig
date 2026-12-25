const java = @import("java");
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const BlockBreakable = @import("BlockBreakable.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockPortal = @This();

pub const Base = BlockBreakable;

base: BlockBreakable,

/// java: BlockPortal.<init>(II)V
pub fn init(self: *BlockPortal, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.base.initWithTexture(kind, id, texture, Material.portal);
    self.base.local_flag = false;
}

/// java: BlockPortal.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockPortal, _: *World, _: i32, _: i32, _: i32) ?*AxisAlignedBB {
    return null;
}

/// java: BlockPortal.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(self: *BlockPortal, access: IBlockAccess, x: i32, y: i32, z: i32) void {
    if (access.getBlockId(x - 1, y, z) != self.base.base.block_id and access.getBlockId(x + 1, y, z) != self.base.base.block_id) {
        const var5: f32 = 2.0 / 16.0;
        const var6: f32 = 0.5;
        self.base.base.setBlockBounds(0.5 - var5, 0.0, 0.5 - var6, 0.5 + var5, 1.0, 0.5 + var6);
    } else {
        const var5: f32 = 0.5;
        const var6: f32 = 2.0 / 16.0;
        self.base.base.setBlockBounds(0.5 - var5, 0.0, 0.5 - var6, 0.5 + var5, 1.0, 0.5 + var6);
    }
}

/// java: BlockPortal.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockPortal) bool {
    return false;
}

/// java: BlockPortal.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockPortal) bool {
    return false;
}

/// java: BlockPortal.tryToCreatePortal(LWorld;III)Z
pub fn tryToCreatePortal(_: *BlockPortal, world: *World, x_in: i32, y: i32, z_in: i32) bool {
    var x = x_in;
    var z = z_in;
    var var5: i8 = 0;
    var var6: i8 = 0;
    if (world.getBlockId(x - 1, y, z) == Blocks.id.obsidian or world.getBlockId(x + 1, y, z) == Blocks.id.obsidian) {
        var5 = 1;
    }
    if (world.getBlockId(x, y, z - 1) == Blocks.id.obsidian or world.getBlockId(x, y, z + 1) == Blocks.id.obsidian) {
        var6 = 1;
    }
    if (var5 == var6) {
        return false;
    }
    if (world.getBlockId(x - var5, y, z - var6) == 0) {
        x -= var5;
        z -= var6;
    }
    var var7: i32 = -1;
    while (var7 <= 2) : (var7 += 1) {
        var var8: i32 = -1;
        while (var8 <= 3) : (var8 += 1) {
            const var9 = var7 == -1 or var7 == 2 or var8 == -1 or var8 == 3;
            if (var7 != -1 and var7 != 2 or var8 != -1 and var8 != 3) {
                const var10 = world.getBlockId(x + var5 * var7, y + var8, z + var6 * var7);
                if (var9) {
                    if (var10 != Blocks.id.obsidian) {
                        return false;
                    }
                } else if (var10 != 0 and var10 != Blocks.id.fire) {
                    return false;
                }
            }
        }
    }
    world.editing_blocks = true;
    var var7b: i32 = 0;
    while (var7b < 2) : (var7b += 1) {
        var var8b: i32 = 0;
        while (var8b < 3) : (var8b += 1) {
            _ = world.setBlockWithNotify(x + var5 * var7b, y + var8b, z + var6 * var7b, Blocks.id.portal);
        }
    }
    world.editing_blocks = false;
    return true;
}

/// java: BlockPortal.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockPortal, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    var var6: i8 = 0;
    var var7: i8 = 1;
    if (world.getBlockId(x - 1, y, z) == self.base.base.block_id or world.getBlockId(x + 1, y, z) == self.base.base.block_id) {
        var6 = 1;
        var7 = 0;
    }
    var var8 = y;
    while (world.getBlockId(x, var8 - 1, z) == self.base.base.block_id) : (var8 -= 1) {}
    if (world.getBlockId(x, var8 - 1, z) != Blocks.id.obsidian) {
        _ = world.setBlockWithNotify(x, y, z, 0);
    } else {
        var var9: i32 = 1;
        while (var9 < 4 and world.getBlockId(x, var8 + var9, z) == self.base.base.block_id) : (var9 += 1) {}
        if (var9 == 3 and world.getBlockId(x, var8 + var9, z) == Blocks.id.obsidian) {
            const var10 = world.getBlockId(x - 1, y, z) == self.base.base.block_id or world.getBlockId(x + 1, y, z) == self.base.base.block_id;
            const var11 = world.getBlockId(x, y, z - 1) == self.base.base.block_id or world.getBlockId(x, y, z + 1) == self.base.base.block_id;
            if (var10 and var11) {
                _ = world.setBlockWithNotify(x, y, z, 0);
            } else if ((world.getBlockId(x + var6, y, z + var7) != Blocks.id.obsidian or world.getBlockId(x - var6, y, z - var7) != self.base.base.block_id) and (world.getBlockId(x - var6, y, z - var7) != Blocks.id.obsidian or world.getBlockId(x + var6, y, z + var7) != self.base.base.block_id)) {
                _ = world.setBlockWithNotify(x, y, z, 0);
            }
        } else {
            _ = world.setBlockWithNotify(x, y, z, 0);
        }
    }
}

/// java: BlockPortal.shouldSideBeRendered(LIBlockAccess;IIII)Z
pub fn shouldSideBeRendered(self: *BlockPortal, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) bool {
    if (access.getBlockId(x, y, z) == self.base.base.block_id) {
        return false;
    }
    const var6 = access.getBlockId(x - 1, y, z) == self.base.base.block_id and access.getBlockId(x - 2, y, z) != self.base.base.block_id;
    const var7 = access.getBlockId(x + 1, y, z) == self.base.base.block_id and access.getBlockId(x + 2, y, z) != self.base.base.block_id;
    const var8 = access.getBlockId(x, y, z - 1) == self.base.base.block_id and access.getBlockId(x, y, z - 2) != self.base.base.block_id;
    const var9 = access.getBlockId(x, y, z + 1) == self.base.base.block_id and access.getBlockId(x, y, z + 2) != self.base.base.block_id;
    const var10 = var6 or var7;
    const var11 = var8 or var9;
    return if (var10 and face == 4) true else if (var10 and face == 5) true else if (var11 and face == 2) true else var11 and face == 3;
}

/// java: BlockPortal.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockPortal, _: *java.Random) i32 {
    return 0;
}

/// java: BlockPortal.getRenderBlockPass()I
pub fn getRenderBlockPass(_: *BlockPortal) i32 {
    return 1;
}

/// java: BlockPortal.onEntityCollidedWithBlock(LWorld;IIILEntity;)V
pub fn onEntityCollidedWithBlock(_: *BlockPortal, _: *World, _: i32, _: i32, _: i32, entity: *Entity) void {
    if (entity.ridingEntity() == null and entity.riddenByEntity() == null) {
        oop.virtual(Entity, "setInPortal", entity, .{});
    }
}

/// java: BlockPortal.randomDisplayTick(LWorld;IIILjava/util/Random;)V
pub fn randomDisplayTick(self: *BlockPortal, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    if (rand.nextIntBound(100) == 0) {
        world.playSoundEffect(
            @as(f64, @floatFromInt(x)) + 0.5,
            @as(f64, @floatFromInt(y)) + 0.5,
            @as(f64, @floatFromInt(z)) + 0.5,
            "portal.portal",
            1.0,
            rand.nextFloat() * 0.4 + 0.8,
        );
    }
    var var6: i32 = 0;
    while (var6 < 4) : (var6 += 1) {
        var var7: f64 = @floatCast(@as(f32, @floatFromInt(x)) + rand.nextFloat());
        const var9: f64 = @floatCast(@as(f32, @floatFromInt(y)) + rand.nextFloat());
        var var11: f64 = @floatCast(@as(f32, @floatFromInt(z)) + rand.nextFloat());
        var var13: f64 = 0.0;
        var var15: f64 = 0.0;
        var var17: f64 = 0.0;
        const var19: i32 = rand.nextIntBound(2) * 2 - 1;
        var13 = (@as(f64, rand.nextFloat()) - 0.5) * 0.5;
        var15 = (@as(f64, rand.nextFloat()) - 0.5) * 0.5;
        var17 = (@as(f64, rand.nextFloat()) - 0.5) * 0.5;
        if (world.getBlockId(x - 1, y, z) != self.base.base.block_id and world.getBlockId(x + 1, y, z) != self.base.base.block_id) {
            var7 = @as(f64, @floatFromInt(x)) + 0.5 + 0.25 * @as(f64, @floatFromInt(var19));
            var13 = @floatCast(rand.nextFloat() * 2.0 * @as(f32, @floatFromInt(var19)));
        } else {
            var11 = @as(f64, @floatFromInt(z)) + 0.5 + 0.25 * @as(f64, @floatFromInt(var19));
            var17 = @floatCast(rand.nextFloat() * 2.0 * @as(f32, @floatFromInt(var19)));
        }
        world.spawnParticle("portal", var7, var9, var11, var13, var15, var17);
    }
}
