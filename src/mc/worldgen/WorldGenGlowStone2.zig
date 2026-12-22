const java = @import("java");

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenGlowStone2 = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,

/// java: WorldGenGlowStone2.<init>()V
pub fn init(self: *WorldGenGlowStone2) void {
    self.base.init();
    self.base.kind = .world_gen_glow_stone2;
}

/// java: WorldGenGlowStone2.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenGlowStone2, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    _ = self;
    if (!world.isAirBlock(x, y, z)) {
        return false;
    } else if (world.getBlockId(x, y +% 1, z) != Blocks.id.netherrack) {
        return false;
    } else {
        _ = world.setBlockWithNotify(x, y, z, Blocks.id.glowStone);

        var i: i32 = 0;
        while (i < 1500) : (i += 1) {
            const gx = x +% rand.nextIntBound(8) -% rand.nextIntBound(8);
            const gy = y -% rand.nextIntBound(12);
            const gz = z +% rand.nextIntBound(8) -% rand.nextIntBound(8);
            if (world.getBlockId(gx, gy, gz) == 0) {
                var neighbor_count: i32 = 0;

                var dir: i32 = 0;
                while (dir < 6) : (dir += 1) {
                    var block_id: i32 = 0;
                    if (dir == 0) {
                        block_id = world.getBlockId(gx -% 1, gy, gz);
                    }

                    if (dir == 1) {
                        block_id = world.getBlockId(gx +% 1, gy, gz);
                    }

                    if (dir == 2) {
                        block_id = world.getBlockId(gx, gy -% 1, gz);
                    }

                    if (dir == 3) {
                        block_id = world.getBlockId(gx, gy +% 1, gz);
                    }

                    if (dir == 4) {
                        block_id = world.getBlockId(gx, gy, gz -% 1);
                    }

                    if (dir == 5) {
                        block_id = world.getBlockId(gx, gy, gz +% 1);
                    }

                    if (block_id == Blocks.id.glowStone) {
                        neighbor_count += 1;
                    }
                }

                if (neighbor_count == 1) {
                    _ = world.setBlockWithNotify(gx, gy, gz, Blocks.id.glowStone);
                }
            }
        }

        return true;
    }
}
