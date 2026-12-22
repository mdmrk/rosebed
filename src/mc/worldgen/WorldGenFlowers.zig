const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenFlowers = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,
plant_block_id: i32,

/// java: WorldGenFlowers.<init>(I)V
pub fn init(self: *WorldGenFlowers, plant_block_id: i32) void {
    self.base.init();
    self.base.kind = .flowers;
    self.plant_block_id = plant_block_id;
}

/// java: WorldGenFlowers.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenFlowers, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    for (0..64) |_| {
        const plant_x = x +% rand.nextIntBound(8) -% rand.nextIntBound(8);
        const plant_y = y +% rand.nextIntBound(4) -% rand.nextIntBound(4);
        const plant_z = z +% rand.nextIntBound(8) -% rand.nextIntBound(8);
        if (world.isAirBlock(plant_x, plant_y, plant_z) and oop.virtual(Block, "canBlockStay", Block.blocksList[@intCast(self.plant_block_id)].?, .{ world, plant_x, plant_y, plant_z })) {
            _ = world.setBlock(plant_x, plant_y, plant_z, self.plant_block_id);
        }
    }

    return true;
}
