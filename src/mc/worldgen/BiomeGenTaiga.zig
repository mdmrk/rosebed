const java = @import("java");

const BiomeGenBase = @import("BiomeGenBase.zig");

const BiomeGenTaiga = @This();

pub const Base = BiomeGenBase;

base: BiomeGenBase,

/// java: BiomeGenTaiga.<init>()V
pub fn init(self: *BiomeGenTaiga) void {
    self.base.init();
    self.base.kind = .taiga;
    self.base.spawnable_creature_list = &BiomeGenBase.wolf_creatures;
}

/// java: BiomeGenTaiga.getRandomWorldGenForTrees(Ljava/util/Random;)LWorldGenerator;
pub fn getRandomWorldGenForTrees(_: *BiomeGenTaiga, rand: *java.Random) BiomeGenBase.Trees {
    return if (rand.nextIntBound(3) == 0) .create(.taiga1) else .create(.taiga2);
}
