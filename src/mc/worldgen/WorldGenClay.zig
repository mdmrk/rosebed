const java = @import("java");

const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenClay = @This();

const pi: f64 = 3.141592653589793;

pub const Base = WorldGenerator;

base: WorldGenerator,
clay_block_id: i32,
number_of_blocks: i32,

/// java: WorldGenClay.<init>(I)V
pub fn init(self: *WorldGenClay, number_of_blocks: i32) void {
    self.base.init();
    self.base.kind = .clay;
    self.clay_block_id = Blocks.id.blockClay;
    self.number_of_blocks = number_of_blocks;
}

/// java: WorldGenClay.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenClay, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    if (world.getBlockMaterial(x, y, z) != Material.water) {
        return false;
    }
    const var6 = rand.nextFloat() * @as(f32, @floatCast(pi));
    const var7 = @as(f64, @as(f32, @floatFromInt(x +% 8)) + MathHelper.sin(var6) * @as(f32, @floatFromInt(self.number_of_blocks)) / @as(f32, 8.0));
    const var9 = @as(f64, @as(f32, @floatFromInt(x +% 8)) - MathHelper.sin(var6) * @as(f32, @floatFromInt(self.number_of_blocks)) / @as(f32, 8.0));
    const var11 = @as(f64, @as(f32, @floatFromInt(z +% 8)) + MathHelper.cos(var6) * @as(f32, @floatFromInt(self.number_of_blocks)) / @as(f32, 8.0));
    const var13 = @as(f64, @as(f32, @floatFromInt(z +% 8)) - MathHelper.cos(var6) * @as(f32, @floatFromInt(self.number_of_blocks)) / @as(f32, 8.0));
    const var15 = @as(f64, @floatFromInt(y +% rand.nextIntBound(3) +% 2));
    const var17 = @as(f64, @floatFromInt(y +% rand.nextIntBound(3) +% 2));

    var var19: i32 = 0;
    while (var19 <= self.number_of_blocks) : (var19 += 1) {
        const var20 = var7 + (var9 - var7) * @as(f64, @floatFromInt(var19)) / @as(f64, @floatFromInt(self.number_of_blocks));
        const var22 = var15 + (var17 - var15) * @as(f64, @floatFromInt(var19)) / @as(f64, @floatFromInt(self.number_of_blocks));
        const var24 = var11 + (var13 - var11) * @as(f64, @floatFromInt(var19)) / @as(f64, @floatFromInt(self.number_of_blocks));
        const var26 = rand.nextDouble() * @as(f64, @floatFromInt(self.number_of_blocks)) / @as(f64, 16.0);
        const var28 = @as(f64, MathHelper.sin(@as(f32, @floatFromInt(var19)) * @as(f32, @floatCast(pi)) / @as(f32, @floatFromInt(self.number_of_blocks))) + @as(f32, 1.0)) * var26 + @as(f64, 1.0);
        const var30 = @as(f64, MathHelper.sin(@as(f32, @floatFromInt(var19)) * @as(f32, @floatCast(pi)) / @as(f32, @floatFromInt(self.number_of_blocks))) + @as(f32, 1.0)) * var26 + @as(f64, 1.0);
        const var32 = MathHelper.floorDouble(var20 - var28 / @as(f64, 2.0));
        const var33 = MathHelper.floorDouble(var20 + var28 / @as(f64, 2.0));
        const var34 = MathHelper.floorDouble(var22 - var30 / @as(f64, 2.0));
        const var35 = MathHelper.floorDouble(var22 + var30 / @as(f64, 2.0));
        const var36 = MathHelper.floorDouble(var24 - var28 / @as(f64, 2.0));
        const var37 = MathHelper.floorDouble(var24 + var28 / @as(f64, 2.0));

        var var38: i32 = var32;
        while (var38 <= var33) : (var38 += 1) {
            var var39: i32 = var34;
            while (var39 <= var35) : (var39 += 1) {
                var var40: i32 = var36;
                while (var40 <= var37) : (var40 += 1) {
                    const var41 = (@as(f64, @floatFromInt(var38)) + @as(f64, 0.5) - var20) / (var28 / @as(f64, 2.0));
                    const var43 = (@as(f64, @floatFromInt(var39)) + @as(f64, 0.5) - var22) / (var30 / @as(f64, 2.0));
                    const var45 = (@as(f64, @floatFromInt(var40)) + @as(f64, 0.5) - var24) / (var28 / @as(f64, 2.0));
                    if (var41 * var41 + var43 * var43 + var45 * var45 < @as(f64, 1.0)) {
                        const var47 = world.getBlockId(var38, var39, var40);
                        if (var47 == Blocks.id.sand) {
                            _ = world.setBlock(var38, var39, var40, self.clay_block_id);
                        }
                    }
                }
            }
        }
    }

    return true;
}
