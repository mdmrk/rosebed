const java = @import("java");

const Blocks = @import("../block/Blocks.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenMinable = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,
minable_block_id: i32,
number_of_blocks: i32,

/// java: WorldGenMinable.<init>(II)V
pub fn init(self: *WorldGenMinable, minable_block_id: i32, number_of_blocks: i32) void {
    self.base.init();
    self.base.kind = .minable;
    self.minable_block_id = minable_block_id;
    self.number_of_blocks = number_of_blocks;
}

/// java: WorldGenMinable.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenMinable, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    const var6: f32 = rand.nextFloat() * @as(f32, @floatCast(java.Math.PI));
    const var7: f64 = @as(f64, @floatCast(@as(f32, @floatFromInt(x +% 8)) + MathHelper.sin(var6) * @as(f32, @floatFromInt(self.number_of_blocks)) / @as(f32, 8.0)));
    const var9: f64 = @as(f64, @floatCast(@as(f32, @floatFromInt(x +% 8)) - MathHelper.sin(var6) * @as(f32, @floatFromInt(self.number_of_blocks)) / @as(f32, 8.0)));
    const var11: f64 = @as(f64, @floatCast(@as(f32, @floatFromInt(z +% 8)) + MathHelper.cos(var6) * @as(f32, @floatFromInt(self.number_of_blocks)) / @as(f32, 8.0)));
    const var13: f64 = @as(f64, @floatCast(@as(f32, @floatFromInt(z +% 8)) - MathHelper.cos(var6) * @as(f32, @floatFromInt(self.number_of_blocks)) / @as(f32, 8.0)));
    const var15: f64 = @as(f64, @floatFromInt(y +% rand.nextIntBound(3) +% 2));
    const var17: f64 = @as(f64, @floatFromInt(y +% rand.nextIntBound(3) +% 2));

    var var19: i32 = 0;
    while (var19 <= self.number_of_blocks) : (var19 += 1) {
        const var20: f64 = var7 + (var9 - var7) * @as(f64, @floatFromInt(var19)) / @as(f64, @floatFromInt(self.number_of_blocks));
        const var22: f64 = var15 + (var17 - var15) * @as(f64, @floatFromInt(var19)) / @as(f64, @floatFromInt(self.number_of_blocks));
        const var24: f64 = var11 + (var13 - var11) * @as(f64, @floatFromInt(var19)) / @as(f64, @floatFromInt(self.number_of_blocks));
        const var26: f64 = rand.nextDouble() * @as(f64, @floatFromInt(self.number_of_blocks)) / @as(f64, 16.0);
        const sin_f: f32 = MathHelper.sin(@as(f32, @floatFromInt(var19)) * @as(f32, @floatCast(java.Math.PI)) / @as(f32, @floatFromInt(self.number_of_blocks))) + @as(f32, 1.0);
        const var28: f64 = @as(f64, @floatCast(sin_f)) * var26 + @as(f64, 1.0);
        const var30: f64 = @as(f64, @floatCast(sin_f)) * var26 + @as(f64, 1.0);
        const var32: i32 = MathHelper.floorDouble(var20 - var28 / @as(f64, 2.0));
        const var33: i32 = MathHelper.floorDouble(var22 - var30 / @as(f64, 2.0));
        const var34: i32 = MathHelper.floorDouble(var24 - var28 / @as(f64, 2.0));
        const var35: i32 = MathHelper.floorDouble(var20 + var28 / @as(f64, 2.0));
        const var36: i32 = MathHelper.floorDouble(var22 + var30 / @as(f64, 2.0));
        const var37: i32 = MathHelper.floorDouble(var24 + var28 / @as(f64, 2.0));

        var var38: i32 = var32;
        while (var38 <= var35) : (var38 += 1) {
            const var39: f64 = (@as(f64, @floatFromInt(var38)) + @as(f64, 0.5) - var20) / (var28 / @as(f64, 2.0));
            if (var39 * var39 < @as(f64, 1.0)) {
                var var41: i32 = var33;
                while (var41 <= var36) : (var41 += 1) {
                    const var42: f64 = (@as(f64, @floatFromInt(var41)) + @as(f64, 0.5) - var22) / (var30 / @as(f64, 2.0));
                    if (var39 * var39 + var42 * var42 < @as(f64, 1.0)) {
                        var var44: i32 = var34;
                        while (var44 <= var37) : (var44 += 1) {
                            const var45: f64 = (@as(f64, @floatFromInt(var44)) + @as(f64, 0.5) - var24) / (var28 / @as(f64, 2.0));
                            if (var39 * var39 + var42 * var42 + var45 * var45 < @as(f64, 1.0) and world.getBlockId(var38, var41, var44) == Blocks.id.stone) {
                                _ = world.setBlock(var38, var41, var44, self.minable_block_id);
                            }
                        }
                    }
                }
            }
        }
    }

    return true;
}
