const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const EnumSkyBlock = @import("../util/EnumSkyBlock.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenLakes = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,
field_15235_a: i32,

/// java: WorldGenLakes.<init>(I)V
pub fn init(self: *WorldGenLakes, block_id: i32) void {
    self.base.init();
    self.base.kind = .lakes;
    self.field_15235_a = block_id;
}

/// java: WorldGenLakes.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenLakes, world: *World, rand: *java.Random, x_in: i32, y_in: i32, z_in: i32) bool {
    var x = x_in;
    var y = y_in;
    var z = z_in;

    x -%= 8;
    z -%= 8;

    while (y > 0 and world.isAirBlock(x, y, z)) {
        y -%= 1;
    }

    y -%= 4;

    var var6 = @as([2048]bool, @splat(false));
    const var7 = rand.nextIntBound(4) + 4;

    var var8: i32 = 0;
    while (var8 < var7) : (var8 += 1) {
        const var9 = rand.nextDouble() * 6.0 + 3.0;
        const var11 = rand.nextDouble() * 4.0 + 2.0;
        const var13 = rand.nextDouble() * 6.0 + 3.0;
        const var15 = rand.nextDouble() * (16.0 - var9 - 2.0) + 1.0 + var9 / 2.0;
        const var17 = rand.nextDouble() * (8.0 - var11 - 4.0) + 2.0 + var11 / 2.0;
        const var19 = rand.nextDouble() * (16.0 - var13 - 2.0) + 1.0 + var13 / 2.0;

        var var21: i32 = 1;
        while (var21 < 15) : (var21 += 1) {
            var var22: i32 = 1;
            while (var22 < 15) : (var22 += 1) {
                var var23: i32 = 1;
                while (var23 < 7) : (var23 += 1) {
                    const var24 = (@as(f64, @floatFromInt(var21)) - var15) / (var9 / 2.0);
                    const var26 = (@as(f64, @floatFromInt(var23)) - var17) / (var11 / 2.0);
                    const var28 = (@as(f64, @floatFromInt(var22)) - var19) / (var13 / 2.0);
                    const var30 = var24 * var24 + var26 * var26 + var28 * var28;
                    if (var30 < 1.0) {
                        var6[@intCast((var21 * 16 + var22) * 8 + var23)] = true;
                    }
                }
            }
        }
    }

    var var10: i32 = 0;
    var var32: i32 = 0;
    var var33: bool = false;
    var8 = 0;
    while (var8 < 16) : (var8 += 1) {
        var32 = 0;
        while (var32 < 16) : (var32 += 1) {
            var10 = 0;
            while (var10 < 8) : (var10 += 1) {
                var33 = !var6[@intCast((var8 * 16 + var32) * 8 + var10)] and
                    ((var8 < 15 and var6[@intCast(((var8 + 1) * 16 + var32) * 8 + var10)]) or
                        (var8 > 0 and var6[@intCast(((var8 - 1) * 16 + var32) * 8 + var10)]) or
                        (var32 < 15 and var6[@intCast((var8 * 16 + var32 + 1) * 8 + var10)]) or
                        (var32 > 0 and var6[@intCast((var8 * 16 + (var32 - 1)) * 8 + var10)]) or
                        (var10 < 7 and var6[@intCast((var8 * 16 + var32) * 8 + var10 + 1)]) or
                        (var10 > 0 and var6[@intCast((var8 * 16 + var32) * 8 + (var10 - 1))]));
                if (var33) {
                    const var12 = world.getBlockMaterial(x + var8, y + var10, z + var32);
                    if (var10 >= 4 and oop.virtual(Material, "getIsLiquid", var12, .{})) {
                        return false;
                    }

                    if (var10 < 4 and !oop.virtual(Material, "isSolid", var12, .{}) and world.getBlockId(x + var8, y + var10, z + var32) != self.field_15235_a) {
                        return false;
                    }
                }
            }
        }
    }

    var8 = 0;
    while (var8 < 16) : (var8 += 1) {
        var32 = 0;
        while (var32 < 16) : (var32 += 1) {
            var10 = 0;
            while (var10 < 8) : (var10 += 1) {
                if (var6[@intCast((var8 * 16 + var32) * 8 + var10)]) {
                    _ = world.setBlock(x + var8, y + var10, z + var32, if (var10 >= 4) 0 else self.field_15235_a);
                }
            }
        }
    }

    var8 = 0;
    while (var8 < 16) : (var8 += 1) {
        var32 = 0;
        while (var32 < 16) : (var32 += 1) {
            var10 = 4;
            while (var10 < 8) : (var10 += 1) {
                if (var6[@intCast((var8 * 16 + var32) * 8 + var10)] and
                    world.getBlockId(x + var8, y + var10 - 1, z + var32) == Blocks.id.dirt and
                    world.getSavedLightValue(EnumSkyBlock.EnumSkyBlock.sky, x + var8, y + var10, z + var32) > 0)
                {
                    _ = world.setBlock(x + var8, y + var10 - 1, z + var32, Blocks.id.grass);
                }
            }
        }
    }

    if (Block.blocksList[@intCast(self.field_15235_a)].?.block_material == Material.lava) {
        var8 = 0;
        while (var8 < 16) : (var8 += 1) {
            var32 = 0;
            while (var32 < 16) : (var32 += 1) {
                var10 = 0;
                while (var10 < 8) : (var10 += 1) {
                    var33 = !var6[@intCast((var8 * 16 + var32) * 8 + var10)] and
                        ((var8 < 15 and var6[@intCast(((var8 + 1) * 16 + var32) * 8 + var10)]) or
                            (var8 > 0 and var6[@intCast(((var8 - 1) * 16 + var32) * 8 + var10)]) or
                            (var32 < 15 and var6[@intCast((var8 * 16 + var32 + 1) * 8 + var10)]) or
                            (var32 > 0 and var6[@intCast((var8 * 16 + (var32 - 1)) * 8 + var10)]) or
                            (var10 < 7 and var6[@intCast((var8 * 16 + var32) * 8 + var10 + 1)]) or
                            (var10 > 0 and var6[@intCast((var8 * 16 + var32) * 8 + (var10 - 1))]));
                    if (var33 and (var10 < 4 or rand.nextIntBound(2) != 0) and
                        oop.virtual(Material, "isSolid", world.getBlockMaterial(x + var8, y + var10, z + var32), .{}))
                    {
                        _ = world.setBlock(x + var8, y + var10, z + var32, Blocks.id.stone);
                    }
                }
            }
        }
    }

    return true;
}
