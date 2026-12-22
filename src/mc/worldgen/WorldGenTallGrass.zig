const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenTallGrass = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,
field_28060_a: i32,
field_28059_b: i32,

/// java: WorldGenTallGrass.<init>(II)V
pub fn init(self: *WorldGenTallGrass, var1: i32, var2: i32) void {
    self.base.init();
    self.base.kind = .tall_grass;
    self.field_28060_a = var1;
    self.field_28059_b = var2;
}

/// java: WorldGenTallGrass.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenTallGrass, world: *World, rand: *java.Random, x0: i32, y0: i32, z0: i32) bool {
    const x = x0;
    var y = y0;
    const z = z0;

    while (true) {
        const block_id = world.getBlockId(x, y, z);
        if ((block_id != 0 and block_id != Blocks.id.leaves) or y <= 0) {
            for (0..128) |_| {
                const plant_x = x +% rand.nextIntBound(8) -% rand.nextIntBound(8);
                const plant_y = y +% rand.nextIntBound(4) -% rand.nextIntBound(4);
                const plant_z = z +% rand.nextIntBound(8) -% rand.nextIntBound(8);
                if (world.isAirBlock(plant_x, plant_y, plant_z) and oop.virtual(Block, "canBlockStay", Block.blocksList[@intCast(self.field_28060_a)].?, .{ world, plant_x, plant_y, plant_z })) {
                    _ = world.setBlockAndMetadata(plant_x, plant_y, plant_z, self.field_28060_a, self.field_28059_b);
                }
            }

            return true;
        }

        y = y -% 1;
    }
}
