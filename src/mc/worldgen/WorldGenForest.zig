const java = @import("java");

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenForest = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,

/// java: WorldGenForest.<init>()V
pub fn init(self: *WorldGenForest) void {
    self.base.init();
    self.base.kind = .forest;
}

/// java: WorldGenForest.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenForest, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    _ = self;
    const height = rand.nextIntBound(3) +% 5;
    var can_place = true;
    if (y >= 1 and y +% height +% 1 <= 128) {
        var yy: i32 = undefined;
        var xx: i32 = undefined;
        var zz: i32 = undefined;
        var block_id: i32 = undefined;
        yy = y;
        while (yy <= y +% 1 +% height) : (yy +%= 1) {
            var var9: i8 = 1;
            if (yy == y) {
                var9 = 0;
            }

            if (yy >= y +% 1 +% height -% 2) {
                var9 = 2;
            }

            xx = x -% @as(i32, var9);
            while (xx <= x +% var9 and can_place) : (xx +%= 1) {
                zz = z -% @as(i32, var9);
                while (zz <= z +% var9 and can_place) : (zz +%= 1) {
                    if (yy >= 0 and yy < 128) {
                        block_id = world.getBlockId(xx, yy, zz);
                        if (block_id != 0 and block_id != Blocks.id.leaves) {
                            can_place = false;
                        }
                    } else {
                        can_place = false;
                    }
                }
            }
        }

        if (!can_place) {
            return false;
        } else {
            yy = world.getBlockId(x, y -% 1, z);
            if ((yy == Blocks.id.grass or yy == Blocks.id.dirt) and y < 128 -% height -% 1) {
                _ = world.setBlock(x, y -% 1, z, Blocks.id.dirt);

                var var16: i32 = undefined;
                var16 = y -% 3 +% height;
                while (var16 <= y +% height) : (var16 +%= 1) {
                    xx = var16 -% (y +% height);
                    zz = 1 -% @divTrunc(xx, 2);

                    var var12 = x -% zz;
                    while (var12 <= x +% zz) : (var12 +%= 1) {
                        const var13 = var12 -% x;

                        var var14 = z -% zz;
                        while (var14 <= z +% zz) : (var14 +%= 1) {
                            const var15 = var14 -% z;
                            if ((@abs(var13) != zz or @abs(var15) != zz or rand.nextIntBound(2) != 0 and xx != 0) and !Block.opaqueCubeLookup[@intCast(world.getBlockId(var12, var16, var14))]) {
                                _ = world.setBlockAndMetadata(var12, var16, var14, Blocks.id.leaves, 2);
                            }
                        }
                    }
                }

                var16 = 0;
                while (var16 < height) : (var16 +%= 1) {
                    xx = world.getBlockId(x, y +% var16, z);
                    if (xx == 0 or xx == Blocks.id.leaves) {
                        _ = world.setBlockAndMetadata(x, y +% var16, z, Blocks.id.wood, 2);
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
