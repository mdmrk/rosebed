const java = @import("java");

const Blocks = @import("../block/Blocks.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenFire = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,

/// java: WorldGenFire.<init>()V
pub fn init(self: *WorldGenFire) void {
    self.base.init();
    self.base.kind = .fire;
}

/// java: WorldGenFire.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(_: *WorldGenFire, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    for (0..64) |_| {
        const fire_x = x +% rand.nextIntBound(8) -% rand.nextIntBound(8);
        const fire_y = y +% rand.nextIntBound(4) -% rand.nextIntBound(4);
        const fire_z = z +% rand.nextIntBound(8) -% rand.nextIntBound(8);
        if (world.isAirBlock(fire_x, fire_y, fire_z) and world.getBlockId(fire_x, fire_y -% 1, fire_z) == Blocks.id.netherrack) {
            _ = world.setBlockWithNotify(fire_x, fire_y, fire_z, Blocks.id.fire);
        }
    }

    return true;
}
