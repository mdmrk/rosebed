const java = @import("java");

const World = @import("../world/World.zig");

const WorldGenerator = @This();

pub const Kind = enum {
    plain,
    fire,
    flowers,
    liquids,
    dungeons,
    world_gen_pumpkin,
    cactus,
    reed,
    dead_bush,
    tall_grass,
    minable,
    clay,
    glow_stone,
    world_gen_glow_stone2,
    hellLava,
    lakes,
    trees,
    forest,
    world_gen_taiga1,
    taiga2,
    big_tree,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => WorldGenerator,
            .fire => @import("WorldGenFire.zig"),
            .flowers => @import("WorldGenFlowers.zig"),
            .liquids => @import("WorldGenLiquids.zig"),
            .dungeons => @import("WorldGenDungeons.zig"),
            .world_gen_pumpkin => @import("WorldGenPumpkin.zig"),
            .cactus => @import("WorldGenCactus.zig"),
            .reed => @import("WorldGenReed.zig"),
            .dead_bush => @import("WorldGenDeadBush.zig"),
            .tall_grass => @import("WorldGenTallGrass.zig"),
            .minable => @import("WorldGenMinable.zig"),
            .clay => @import("WorldGenClay.zig"),
            .glow_stone => @import("WorldGenGlowStone1.zig"),
            .world_gen_glow_stone2 => @import("WorldGenGlowStone2.zig"),
            .hellLava => @import("WorldGenHellLava.zig"),
            .lakes => @import("WorldGenLakes.zig"),
            .trees => @import("WorldGenTrees.zig"),
            .forest => @import("WorldGenForest.zig"),
            .world_gen_taiga1 => @import("WorldGenTaiga1.zig"),
            .taiga2 => @import("WorldGenTaiga2.zig"),
            .big_tree => @import("WorldGenBigTree.zig"),
        };
    }
};

kind: Kind = .plain,

/// java: WorldGenerator.<init>()V
pub fn init(self: *WorldGenerator) void {
    self.* = .{};
}

/// java: WorldGenerator.func_517_a(DDD)V
pub fn setGeneratorPosition(_: *WorldGenerator, _: f64, _: f64, _: f64) void {}

/// java: WorldGenerator.generate(LWorld;Ljava/util/Random;III)Z
pub fn generate(_: *WorldGenerator, _: *World, _: *java.Random, _: i32, _: i32, _: i32) bool {
    unreachable; // abstract: every subclass overrides it
}
