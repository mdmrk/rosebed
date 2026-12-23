const Material = @import("../block/Material.zig");

// The `Class` objects the constants carry.
pub const CreatureClass = enum { imob, entity_animal, entity_water_mob };

/// java: EnumCreatureType.<clinit>()V
/// java: EnumCreatureType.<init>(Ljava/lang/String;ILjava/lang/Class;ILMaterial;Z)V
pub const EnumCreatureType = enum {
    monster,
    creature,
    water_creature,

    /// java: EnumCreatureType.getCreatureClass()Ljava/lang/Class;
    pub fn getCreatureClass(self: EnumCreatureType) CreatureClass {
        return switch (self) {
            .monster => .imob,
            .creature => .entity_animal,
            .water_creature => .entity_water_mob,
        };
    }

    /// java: EnumCreatureType.getMaxNumberOfCreature()I
    pub fn getMaxNumberOfCreature(self: EnumCreatureType) i32 {
        return switch (self) {
            .monster => 70,
            .creature => 15,
            .water_creature => 5,
        };
    }

    /// java: EnumCreatureType.getCreatureMaterial()LMaterial;
    pub fn getCreatureMaterial(self: EnumCreatureType) *Material {
        return switch (self) {
            .monster, .creature => Material.air,
            .water_creature => Material.water,
        };
    }

    /// java: EnumCreatureType.getPeacefulCreature()Z
    pub fn getPeacefulCreature(self: EnumCreatureType) bool {
        return self != .monster;
    }
};
