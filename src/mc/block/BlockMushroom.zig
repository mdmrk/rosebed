const java = @import("java");
const oop = java.oop;

const Block = @import("Block.zig");
const BlockFlower = @import("BlockFlower.zig");
const World = @import("../world/World.zig");

const BlockMushroom = @This();

pub const Base = BlockFlower;

base: BlockFlower,

/// java: BlockMushroom.<init>(II)V
pub fn init(self: *BlockMushroom, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.init(kind, id, texture);
    const inset: f32 = 0.2;
    self.base.base.setBlockBounds(0.5 - inset, 0.0, 0.5 - inset, 0.5 + inset, inset * 2.0, 0.5 + inset);
    _ = self.base.base.setTickOnLoad(true);
}

/// java: BlockMushroom.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockMushroom, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    if (rand.nextIntBound(100) == 0) {
        const nx = x + rand.nextIntBound(3) - 1;
        const ny = y + rand.nextIntBound(2) - rand.nextIntBound(2);
        const nz = z + rand.nextIntBound(3) - 1;
        if (world.isAirBlock(nx, ny, nz) and oop.virtual(BlockMushroom, "canBlockStay", self, .{ world, nx, ny, nz })) {
            _ = x + (rand.nextIntBound(3) - 1);
            _ = z + (rand.nextIntBound(3) - 1);
            if (world.isAirBlock(nx, ny, nz) and oop.virtual(BlockMushroom, "canBlockStay", self, .{ world, nx, ny, nz })) {
                _ = world.setBlockWithNotify(nx, ny, nz, self.base.base.block_id);
            }
        }
    }
}

/// java: BlockMushroom.canThisPlantGrowOnThisBlockID(I)Z
pub fn canThisPlantGrowOnThisBlockID(_: *BlockMushroom, id: i32) bool {
    return Block.opaqueCubeLookup[@intCast(id)];
}

/// java: BlockMushroom.canBlockStay(LWorld;III)Z
pub fn canBlockStay(self: *BlockMushroom, world: *World, x: i32, y: i32, z: i32) bool {
    if (!(y >= 0 and y < 128)) return false;
    if (!(world.getFullBlockLightValue(x, y, z) < 13)) return false;
    return oop.virtual(BlockMushroom, "canThisPlantGrowOnThisBlockID", self, .{world.getBlockId(x, y - 1, z)});
}
