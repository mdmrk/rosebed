const BiomeGenBase = @import("BiomeGenBase.zig");

const SpawnListEntry = @import("SpawnListEntry.zig");

const BiomeGenHell = @This();

const monsters = [_]SpawnListEntry{ .init(.ghast, 10), .init(.pig_zombie, 10) };

pub const Base = BiomeGenBase;

base: BiomeGenBase,

/// java: BiomeGenHell.<init>()V
pub fn init(self: *BiomeGenHell) void {
    self.base.init();
    self.base.kind = .hell;
    self.base.spawnable_monster_list = &monsters;
    self.base.spawnable_creature_list = &.{};
    self.base.spawnable_water_creature_list = &.{};
}
