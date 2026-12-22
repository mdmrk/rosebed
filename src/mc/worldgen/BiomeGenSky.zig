const BiomeGenBase = @import("BiomeGenBase.zig");

const SpawnListEntry = @import("SpawnListEntry.zig");

const BiomeGenSky = @This();

const creatures = [_]SpawnListEntry{.init(.chicken, 10)};

pub const Base = BiomeGenBase;

base: BiomeGenBase,

/// java: BiomeGenSky.<init>()V
pub fn init(self: *BiomeGenSky) void {
    self.base.init();
    self.base.kind = .sky;
    self.base.spawnable_monster_list = &.{};
    self.base.spawnable_creature_list = &creatures;
    self.base.spawnable_water_creature_list = &.{};
}

/// java: BiomeGenSky.getSkyColorByTemp(F)I
pub fn getSkyColorByTemp(_: *BiomeGenSky, _: f32) i32 {
    return 12632319;
}
