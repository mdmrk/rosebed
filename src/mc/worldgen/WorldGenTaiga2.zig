const java = @import("java");

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenTaiga2 = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,

/// java: WorldGenTaiga2.<init>()V
pub fn init(self: *WorldGenTaiga2) void {
    self.base.init();
    self.base.kind = .taiga2;
}

/// java: WorldGenTaiga2.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenTaiga2, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    _ = self;
    const height: i32 = rand.nextIntBound(4) +% 6;
    const trunk_height: i32 = 1 +% rand.nextIntBound(2);
    const canopy_start: i32 = height -% trunk_height;
    const max_radius: i32 = 2 +% rand.nextIntBound(2);
    var can_grass: bool = true;

    if (y >= 1 and y +% height +% 1 <= 128) {
        var yy: i32 = y;
        while (yy <= y +% 1 +% height and can_grass) : (yy += 1) {
            var radius: i32 = 0;
            if (!(yy -% y < trunk_height)) {
                radius = max_radius;
            }
            var xx: i32 = x -% radius;
            while (xx <= x +% radius and can_grass) : (xx += 1) {
                var zz: i32 = z -% radius;
                while (zz <= z +% radius and can_grass) : (zz += 1) {
                    if (yy >= 0 and yy < 128) {
                        const block_id = world.getBlockId(xx, yy, zz);
                        if (block_id != 0 and block_id != Blocks.id.leaves) {
                            can_grass = false;
                        }
                    } else {
                        can_grass = false;
                    }
                }
            }
        }

        if (!can_grass) {
            return false;
        } else {
            const ground_id = world.getBlockId(x, y -% 1, z);
            if ((ground_id == Blocks.id.grass or ground_id == Blocks.id.dirt) and y < 128 -% height -% 1) {
                _ = world.setBlock(x, y -% 1, z, Blocks.id.dirt);
                var radius: i32 = rand.nextIntBound(2);
                var step: i32 = 1;
                var next_radius: i8 = 0;

                var layer: i32 = 0;
                while (layer <= canopy_start) : (layer += 1) {
                    const ly: i32 = y +% height -% layer;

                    var lx: i32 = x -% radius;
                    while (lx <= x +% radius) : (lx += 1) {
                        const dx: i32 = lx -% x;

                        var lz: i32 = z -% radius;
                        while (lz <= z +% radius) : (lz += 1) {
                            const dz: i32 = lz -% z;
                            if ((java.Math.abs(dx) != radius or java.Math.abs(dz) != radius or radius <= 0) and !Block.opaqueCubeLookup[@intCast(world.getBlockId(lx, ly, lz))]) {
                                _ = world.setBlockAndMetadata(lx, ly, lz, Blocks.id.leaves, 1);
                            }
                        }
                    }

                    if (radius >= step) {
                        radius = next_radius;
                        next_radius = 1;
                        step += 1;
                        if (step > max_radius) {
                            step = max_radius;
                        }
                    } else {
                        radius += 1;
                    }
                }

                const trunk_top_offset: i32 = rand.nextIntBound(3);

                var trunk_y: i32 = 0;
                while (trunk_y < height -% trunk_top_offset) : (trunk_y += 1) {
                    const block_id = world.getBlockId(x, y +% trunk_y, z);
                    if (block_id == 0 or block_id == Blocks.id.leaves) {
                        _ = world.setBlockAndMetadata(x, y +% trunk_y, z, Blocks.id.wood, 1);
                    }
                }

                return true;
            } else {
                return false;
            }
        }
    } else {
        return false;
    }
}
