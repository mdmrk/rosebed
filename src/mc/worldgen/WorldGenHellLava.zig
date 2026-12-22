const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenHellLava = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,
field_4158_a: i32,

/// java: WorldGenHellLava.<init>(I)V
pub fn init(self: *WorldGenHellLava, field_4158_a: i32) void {
    self.base.init();
    self.base.kind = .hellLava;
    self.field_4158_a = field_4158_a;
}

/// java: WorldGenHellLava.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenHellLava, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    if (world.getBlockId(x, y + 1, z) != Blocks.id.netherrack) {
        return false;
    } else if (world.getBlockId(x, y, z) != 0 and world.getBlockId(x, y, z) != Blocks.id.netherrack) {
        return false;
    } else {
        var var6: i32 = 0;
        if (world.getBlockId(x - 1, y, z) == Blocks.id.netherrack) {
            var6 += 1;
        }

        if (world.getBlockId(x + 1, y, z) == Blocks.id.netherrack) {
            var6 += 1;
        }

        if (world.getBlockId(x, y, z - 1) == Blocks.id.netherrack) {
            var6 += 1;
        }

        if (world.getBlockId(x, y, z + 1) == Blocks.id.netherrack) {
            var6 += 1;
        }

        if (world.getBlockId(x, y - 1, z) == Blocks.id.netherrack) {
            var6 += 1;
        }

        var var7: i32 = 0;
        if (world.isAirBlock(x - 1, y, z)) {
            var7 += 1;
        }

        if (world.isAirBlock(x + 1, y, z)) {
            var7 += 1;
        }

        if (world.isAirBlock(x, y, z - 1)) {
            var7 += 1;
        }

        if (world.isAirBlock(x, y, z + 1)) {
            var7 += 1;
        }

        if (world.isAirBlock(x, y - 1, z)) {
            var7 += 1;
        }

        if (var6 == 4 and var7 == 1) {
            _ = world.setBlockWithNotify(x, y, z, self.field_4158_a);
            world.scheduled_updates_are_immediate = true;
            oop.virtual(Block, "updateTick", Block.blocksList[@intCast(self.field_4158_a)].?, .{ world, x, y, z, rand });
            world.scheduled_updates_are_immediate = false;
        }

        return true;
    }
}
