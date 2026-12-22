const java = @import("java");

const EntityFallingSand = @import("../entity/EntityFallingSand.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const oop = java.oop;

const BlockSand = @This();

pub const Base = Block;

base: Block,

/// java: BlockSand.<clinit>()V
pub var fall_instantly: bool = false;

/// java: BlockSand.<init>(II)V
pub fn init(self: *BlockSand, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.sand);
}

/// java: BlockSand.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockSand, world: *World, x: i32, y: i32, z: i32) void {
    world.scheduleBlockUpdate(x, y, z, self.base.block_id, oop.virtual(BlockSand, "tickRate", self, .{}));
}

/// java: BlockSand.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockSand, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    world.scheduleBlockUpdate(x, y, z, self.base.block_id, oop.virtual(BlockSand, "tickRate", self, .{}));
}

/// java: BlockSand.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockSand, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    self.tryToFall(world, x, y, z);
}

/// java: BlockSand.tryToFall(LWorld;III)V
fn tryToFall(self: *BlockSand, world: *World, x: i32, y_in: i32, z: i32) void {
    var y = y_in;
    if (canFallBelow(world, x, y -% 1, z) and y >= 0) {
        const range: i32 = 32;
        if (!fall_instantly and world.checkChunksExist(x -% range, y -% range, z -% range, x +% range, y +% range, z +% range)) {
            const entity = EntityFallingSand.create(
                world,
                @as(f32, @floatFromInt(x)) + 0.5,
                @as(f32, @floatFromInt(y)) + 0.5,
                @as(f32, @floatFromInt(z)) + 0.5,
                self.base.block_id,
            );
            _ = world.entityJoinedWorld(&entity.base);
        } else {
            _ = world.setBlockWithNotify(x, y, z, 0);

            while (canFallBelow(world, x, y -% 1, z) and y > 0) {
                y -%= 1;
            }

            if (y > 0) {
                _ = world.setBlockWithNotify(x, y, z, self.base.block_id);
            }
        }
    }
}

/// java: BlockSand.tickRate()I
pub fn tickRate(_: *BlockSand) i32 {
    return 3;
}

/// java: BlockSand.canFallBelow(LWorld;III)Z
pub fn canFallBelow(world: *World, x: i32, y: i32, z: i32) bool {
    const id = world.getBlockId(x, y, z);
    if (id == 0) {
        return true;
    } else if (id == Blocks.id.fire) {
        return true;
    } else {
        const material = Block.blocksList[@intCast(id)].?.block_material;
        return if (material == Material.water) true else material == Material.lava;
    }
}
