const java = @import("java");

const BiomeGenBase = @import("BiomeGenBase.zig");

const BiomeGenRainforest = @This();

pub const Base = BiomeGenBase;

base: BiomeGenBase,

/// java: BiomeGenRainforest.<init>()V
pub fn init(self: *BiomeGenRainforest) void {
    self.base.init();
    self.base.kind = .rainforest;
}

/// java: BiomeGenRainforest.getRandomWorldGenForTrees(Ljava/util/Random;)LWorldGenerator;
pub fn getRandomWorldGenForTrees(_: *BiomeGenRainforest, rand: *java.Random) BiomeGenBase.Trees {
    return if (rand.nextIntBound(3) == 0) .create(.big) else .create(.trees);
}
