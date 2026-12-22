const java = @import("java");

const Block = @import("../block/Block.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenTrees = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,

/// java: WorldGenTrees.<init>()V
pub fn init(self: *WorldGenTrees) void {
    self.base.init();
    self.base.kind = .trees;
}

/// java: WorldGenTrees.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(_: *WorldGenTrees, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    const height = rand.nextIntBound(3) +% 4;
    var can_grow = true;
    if (y >= 1 and y +% height +% 1 <= 128) {
        var yy: i32 = undefined;
        var xx: i32 = undefined;
        var zz: i32 = undefined;
        var block_id: i32 = undefined;
        yy = y;
        while (yy <= y +% 1 +% height) : (yy +%= 1) {
            var layer = @as(i8, 1);
            if (yy == y) {
                layer = 0;
            }

            if (yy >= y +% 1 +% height -% 2) {
                layer = 2;
            }

            xx = x -% @as(i32, layer);
            while (xx <= x +% @as(i32, layer) and can_grow) : (xx +%= 1) {
                zz = z -% @as(i32, layer);
                while (zz <= z +% @as(i32, layer) and can_grow) : (zz +%= 1) {
                    if (yy >= 0 and yy < 128) {
                        block_id = world.getBlockId(xx, yy, zz);
                        if (block_id != 0 and block_id != Block.blocksList[18].?.block_id) {
                            can_grow = false;
                        }
                    } else {
                        can_grow = false;
                    }
                }
            }
        }

        if (!can_grow) {
            return false;
        } else {
            yy = world.getBlockId(x, y -% 1, z);
            if ((yy == Block.blocksList[2].?.block_id or yy == Block.blocksList[3].?.block_id) and y < 128 -% height -% 1) {
                _ = world.setBlock(x, y -% 1, z, Block.blocksList[3].?.block_id);

                var leaf_y: i32 = undefined;
                leaf_y = y -% 3 +% height;
                while (leaf_y <= y +% height) : (leaf_y +%= 1) {
                    const dist_from_top = leaf_y -% (y +% height);
                    const radius = 1 -% @divTrunc(dist_from_top, 2);

                    xx = x -% radius;
                    while (xx <= x +% radius) : (xx +%= 1) {
                        const dx = xx -% x;

                        zz = z -% radius;
                        while (zz <= z +% radius) : (zz +%= 1) {
                            const dz = zz -% z;
                            if (((@abs(dx) != radius or @abs(dz) != radius or rand.nextIntBound(2) != 0 and dist_from_top != 0) and !Block.opaqueCubeLookup[@intCast(world.getBlockId(xx, leaf_y, zz))])) {
                                _ = world.setBlock(xx, leaf_y, zz, Block.blocksList[18].?.block_id);
                            }
                        }
                    }
                }

                leaf_y = 0;
                while (leaf_y < height) : (leaf_y +%= 1) {
                    xx = world.getBlockId(x, y +% leaf_y, z);
                    if (xx == 0 or xx == Block.blocksList[18].?.block_id) {
                        _ = world.setBlock(x, y +% leaf_y, z, Block.blocksList[17].?.block_id);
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
