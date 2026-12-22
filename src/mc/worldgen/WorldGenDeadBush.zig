const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenDeadBush = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,
field_28058_a: i32,

/// java: WorldGenDeadBush.<init>(I)V
pub fn init(self: *WorldGenDeadBush, field_28058_a: i32) void {
    self.base.init();
    self.base.kind = .dead_bush;
    self.field_28058_a = field_28058_a;
}

/// java: WorldGenDeadBush.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenDeadBush, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    var var4: i32 = y;
    while (true) {
        const block_id = world.getBlockId(x, var4, z);
        if ((block_id != 0 and block_id != Blocks.id.leaves) or var4 <= 0) {
            for (0..4) |_| {
                const plant_x = x +% rand.nextIntBound(8) -% rand.nextIntBound(8);
                const plant_y = var4 +% rand.nextIntBound(4) -% rand.nextIntBound(4);
                const plant_z = z +% rand.nextIntBound(8) -% rand.nextIntBound(8);
                if (world.isAirBlock(plant_x, plant_y, plant_z) and oop.virtual(Block, "canBlockStay", Block.blocksList[@intCast(self.field_28058_a)].?, .{ world, plant_x, plant_y, plant_z })) {
                    _ = world.setBlock(plant_x, plant_y, plant_z, self.field_28058_a);
                }
            }
            return true;
        }
        var4 -= 1;
    }
}
