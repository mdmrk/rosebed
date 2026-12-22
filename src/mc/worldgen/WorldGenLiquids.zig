const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const World = @import("../world/World.zig");
const WorldGenerator = @import("WorldGenerator.zig");

const WorldGenLiquids = @This();

pub const Base = WorldGenerator;

base: WorldGenerator,
liquid_block_id: i32,

/// java: WorldGenLiquids.<init>(I)V
pub fn init(self: *WorldGenLiquids, liquid_block_id: i32) void {
    self.base.init();
    self.base.kind = .liquids;
    self.liquid_block_id = liquid_block_id;
}

/// java: WorldGenLiquids.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(self: *WorldGenLiquids, world: *World, rand: *java.Random, x: i32, y: i32, z: i32) bool {
    const stone = Blocks.id.stone;
    if (world.getBlockId(x, y +% 1, z) != stone) return false;
    if (world.getBlockId(x, y -% 1, z) != stone) return false;
    if (world.getBlockId(x, y, z) != 0 and world.getBlockId(x, y, z) != stone) return false;

    var walls: i32 = 0;
    if (world.getBlockId(x -% 1, y, z) == stone) walls += 1;
    if (world.getBlockId(x +% 1, y, z) == stone) walls += 1;
    if (world.getBlockId(x, y, z -% 1) == stone) walls += 1;
    if (world.getBlockId(x, y, z +% 1) == stone) walls += 1;

    var openings: i32 = 0;
    if (world.isAirBlock(x -% 1, y, z)) openings += 1;
    if (world.isAirBlock(x +% 1, y, z)) openings += 1;
    if (world.isAirBlock(x, y, z -% 1)) openings += 1;
    if (world.isAirBlock(x, y, z +% 1)) openings += 1;

    if (walls == 3 and openings == 1) {
        _ = world.setBlockWithNotify(x, y, z, self.liquid_block_id);
        world.scheduled_updates_are_immediate = true;
        oop.virtual(Block, "updateTick", Block.blocksList[@intCast(self.liquid_block_id)].?, .{ world, x, y, z, rand });
        world.scheduled_updates_are_immediate = false;
    }

    return true;
}
