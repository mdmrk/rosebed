const java = @import("java");

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenTaiga1 = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,

/// java: WorldGenTaiga1.<init>()V
pub fn init(self: *WorldGenTaiga1) void {
    self.base.init();
    self.base.kind = .world_gen_taiga1;
}

/// java: WorldGenTaiga1.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(_: *WorldGenTaiga1, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    const var6 = rand.nextIntBound(5) +% 7;
    const var7 = var6 -% rand.nextIntBound(2) -% 3;
    const var8 = var6 -% var7;
    const var9 = 1 +% rand.nextIntBound(var8 +% 1);
    var var10 = true;
    if (y >= 1 and y +% var6 +% 1 <= 128) {
        var var11: i32 = undefined;
        var var13: i32 = undefined;
        var var14: i32 = undefined;
        var var15: i32 = undefined;
        var var18: i32 = undefined;
        var11 = y;
        while (var11 <= y +% 1 +% var6 and var10) : (var11 += 1) {
            if (var11 -% y < var7) {
                var18 = 0;
            } else {
                var18 = var9;
            }

            var13 = x -% var18;
            while (var13 <= x +% var18 and var10) : (var13 += 1) {
                var14 = z -% var18;
                while (var14 <= z +% var18 and var10) : (var14 += 1) {
                    if (var11 >= 0 and var11 < 128) {
                        var15 = world.getBlockId(var13, var11, var14);
                        if (var15 != 0 and var15 != Blocks.id.leaves) {
                            var10 = false;
                        }
                    } else {
                        var10 = false;
                    }
                }
            }
        }

        if (!var10) {
            return false;
        } else {
            var11 = world.getBlockId(x, y -% 1, z);
            if ((var11 == Blocks.id.grass or var11 == Blocks.id.dirt) and y < 128 -% var6 -% 1) {
                _ = world.setBlock(x, y -% 1, z, Blocks.id.dirt);
                var18 = 0;

                var13 = y +% var6;
                while (var13 >= y +% var7) : (var13 -= 1) {
                    var14 = x -% var18;
                    while (var14 <= x +% var18) : (var14 += 1) {
                        var15 = var14 -% x;

                        var var16 = z -% var18;
                        while (var16 <= z +% var18) : (var16 += 1) {
                            const var17 = var16 -% z;
                            if ((java.Math.abs(var15) != var18 or java.Math.abs(var17) != var18 or var18 <= 0) and !Block.opaqueCubeLookup[@intCast(world.getBlockId(var14, var13, var16))]) {
                                _ = world.setBlockAndMetadata(var14, var13, var16, Blocks.id.leaves, 1);
                            }
                        }
                    }

                    if (var18 >= 1 and var13 == y +% var7 +% 1) {
                        var18 -= 1;
                    } else if (var18 < var9) {
                        var18 += 1;
                    }
                }

                var13 = 0;
                while (var13 < var6 -% 1) : (var13 += 1) {
                    var14 = world.getBlockId(x, y +% var13, z);
                    if (var14 == 0 or var14 == Blocks.id.leaves) {
                        _ = world.setBlockAndMetadata(x, y +% var13, z, Blocks.id.wood, 1);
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
