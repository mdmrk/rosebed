const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenPumpkin = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,

/// java: WorldGenPumpkin.<init>()V
pub fn init(self: *WorldGenPumpkin) void {
    self.base.init();
    self.base.kind = .world_gen_pumpkin;
}

/// java: WorldGenPumpkin.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenPumpkin, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    _ = self;
    for (0..64) |_| {
        const plant_x = x +% rand.nextIntBound(8) -% rand.nextIntBound(8);
        const plant_y = y +% rand.nextIntBound(4) -% rand.nextIntBound(4);
        const plant_z = z +% rand.nextIntBound(8) -% rand.nextIntBound(8);
        if (world.isAirBlock(plant_x, plant_y, plant_z) and world.getBlockId(plant_x, plant_y -% 1, plant_z) == Blocks.id.grass and oop.virtual(Block, "canPlaceBlockAt", Block.blocksList[@intCast(Blocks.id.pumpkin)].?, .{ world, plant_x, plant_y, plant_z })) {
            _ = world.setBlockAndMetadata(plant_x, plant_y, plant_z, Blocks.id.pumpkin, rand.nextIntBound(4));
        }
    }

    return true;
}
