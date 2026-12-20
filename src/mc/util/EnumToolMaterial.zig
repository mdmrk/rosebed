const std = @import("std");

/// java: EnumToolMaterial.<clinit>()V (the tags in ordinal order, and their rows in `table`)
pub const EnumToolMaterial = enum {
    wood,
    stone,
    iron,
    emerald,
    gold,

    const Fields = struct {
        harvest_level: i32,
        max_uses: i32,
        efficiency_on_proper_material: f32,
        damage_vs_entity: i32,
    };

    const table: std.EnumArray(EnumToolMaterial, Fields) = .init(.{
        .wood = init(0, 59, 2.0, 0),
        .stone = init(1, 131, 4.0, 1),
        .iron = init(2, 250, 6.0, 2),
        .emerald = init(3, 1561, 8.0, 3),
        .gold = init(0, 32, 12.0, 0),
    });

    /// java: EnumToolMaterial.<init>(Ljava/lang/String;IIIFI)V (name and ordinal are the tag's)
    fn init(harvest_level: i32, max_uses: i32, efficiency_on_proper_material: f32, damage_vs_entity: i32) Fields {
        return .{
            .harvest_level = harvest_level,
            .max_uses = max_uses,
            .efficiency_on_proper_material = efficiency_on_proper_material,
            .damage_vs_entity = damage_vs_entity,
        };
    }

    /// java: EnumToolMaterial.getMaxUses()I
    pub fn getMaxUses(self: EnumToolMaterial) i32 {
        return table.get(self).max_uses;
    }

    /// java: EnumToolMaterial.getEfficiencyOnProperMaterial()F
    pub fn getEfficiencyOnProperMaterial(self: EnumToolMaterial) f32 {
        return table.get(self).efficiency_on_proper_material;
    }

    /// java: EnumToolMaterial.getDamageVsEntity()I
    pub fn getDamageVsEntity(self: EnumToolMaterial) i32 {
        return table.get(self).damage_vs_entity;
    }

    /// java: EnumToolMaterial.getHarvestLevel()I
    pub fn getHarvestLevel(self: EnumToolMaterial) i32 {
        return table.get(self).harvest_level;
    }

    /// java: EnumToolMaterial.values()[LEnumToolMaterial;
    pub fn values() []const EnumToolMaterial {
        return std.enums.values(EnumToolMaterial);
    }
};
