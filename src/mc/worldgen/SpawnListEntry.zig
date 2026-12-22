const SpawnListEntry = @This();

pub const EntityClass = enum { spider, zombie, skeleton, creeper, slime, sheep, pig, chicken, cow, squid, wolf, ghast, pig_zombie };

entity_class: EntityClass,
spawn_rarity_rate: i32,

/// java: SpawnListEntry.<init>(Ljava/lang/Class;I)V
pub fn init(entity_class: EntityClass, spawn_rarity_rate: i32) SpawnListEntry {
    return .{ .entity_class = entity_class, .spawn_rarity_rate = spawn_rarity_rate };
}
