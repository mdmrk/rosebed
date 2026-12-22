const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenReed = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,

/// java: WorldGenReed.<init>()V
pub fn init(self: *WorldGenReed) void {
    self.base.init();
    self.base.kind = .reed;
}

/// java: WorldGenReed.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(_: *WorldGenReed, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    for (0..20) |_| {
        const plant_x = x +% rand.nextIntBound(4) -% rand.nextIntBound(4);
        const plant_y = y;
        const plant_z = z +% rand.nextIntBound(4) -% rand.nextIntBound(4);
        if (world.isAirBlock(plant_x, plant_y, plant_z) and (world.getBlockMaterial(plant_x -% 1, plant_y -% 1, plant_z) == Material.water or world.getBlockMaterial(plant_x +% 1, plant_y -% 1, plant_z) == Material.water or world.getBlockMaterial(plant_x, plant_y -% 1, plant_z -% 1) == Material.water or world.getBlockMaterial(plant_x, plant_y -% 1, plant_z +% 1) == Material.water)) {
            const bound = rand.nextIntBound(3) +% 1;
            const height = 2 +% rand.nextIntBound(bound);

            var k: i32 = 0;
            while (k < height) : (k +%= 1) {
                const yy = plant_y +% k;
                if (oop.virtual(Block, "canBlockStay", Block.blocksList[@intCast(Blocks.id.reed)].?, .{ world, plant_x, yy, plant_z })) {
                    _ = world.setBlock(plant_x, yy, plant_z, Blocks.id.reed);
                }
            }
        }
    }

    return true;
}
