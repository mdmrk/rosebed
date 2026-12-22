const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenCactus = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,

/// java: WorldGenCactus.<init>()V
pub fn init(self: *WorldGenCactus) void {
    self.base.init();
    self.base.kind = .cactus;
}

/// java: WorldGenCactus.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(_: *WorldGenCactus, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    for (0..10) |_| {
        const plant_x = x +% rand.nextIntBound(8) -% rand.nextIntBound(8);
        const plant_y = y +% rand.nextIntBound(4) -% rand.nextIntBound(4);
        const plant_z = z +% rand.nextIntBound(8) -% rand.nextIntBound(8);
        if (world.isAirBlock(plant_x, plant_y, plant_z)) {
            const height = 1 +% rand.nextIntBound(rand.nextIntBound(3) +% 1);

            var i: i32 = 0;
            while (i < height) : (i +%= 1) {
                if (oop.virtual(Block, "canBlockStay", Block.blocksList[81].?, .{ world, plant_x, plant_y +% i, plant_z })) {
                    _ = world.setBlock(plant_x, plant_y +% i, plant_z, 81);
                }
            }
        }
    }

    return true;
}
