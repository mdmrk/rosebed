const java = @import("java");

const BiomeGenBase = @import("BiomeGenBase.zig");

const BiomeGenForest = @This();

pub const Base = BiomeGenBase;

base: BiomeGenBase,

/// java: BiomeGenForest.<init>()V
pub fn init(self: *BiomeGenForest) void {
    self.base.init();
    self.base.kind = .forest;
    self.base.spawnable_creature_list = &BiomeGenBase.wolf_creatures;
}

/// java: BiomeGenForest.getRandomWorldGenForTrees(Ljava/util/Random;)LWorldGenerator;
pub fn getRandomWorldGenForTrees(_: *BiomeGenForest, rand: *java.Random) BiomeGenBase.Trees {
    return if (rand.nextIntBound(5) == 0) .create(.forest) else if (rand.nextIntBound(3) == 0) .create(.big) else .create(.trees);
}
