const MapColor = @import("MapColor.zig");
const MaterialLiquid = @import("MaterialLiquid.zig");
const MaterialLogic = @import("MaterialLogic.zig");
const MaterialPortal = @import("MaterialPortal.zig");
const MaterialTransparent = @import("MaterialTransparent.zig");

const oop = @import("java").oop;

const Material = @This();

pub const Kind = enum {
    plain,
    liquid,
    logic,
    portal,
    transparent,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => Material,
            .liquid => MaterialLiquid,
            .logic => MaterialLogic,
            .portal => MaterialPortal,
            .transparent => MaterialTransparent,
        };
    }
};

pub var air: *Material = undefined;
pub var grassMaterial: *Material = undefined;
pub var ground: *Material = undefined;
pub var wood: *Material = undefined;
pub var rock: *Material = undefined;
pub var iron: *Material = undefined;
pub var water: *Material = undefined;
pub var lava: *Material = undefined;
pub var leaves: *Material = undefined;
pub var plants: *Material = undefined;
pub var sponge: *Material = undefined;
pub var cloth: *Material = undefined;
pub var fire: *Material = undefined;
pub var sand: *Material = undefined;
pub var circuits: *Material = undefined;
pub var glass: *Material = undefined;
pub var tnt: *Material = undefined;
pub var field_4262_q: *Material = undefined;
pub var ice: *Material = undefined;
pub var snow: *Material = undefined;
pub var builtSnow: *Material = undefined;
pub var cactus: *Material = undefined;
pub var clay: *Material = undefined;
pub var pumpkin: *Material = undefined;
pub var portal: *Material = undefined;
pub var cakeMaterial: *Material = undefined;
pub var field_31068_A: *Material = undefined;
pub var field_31067_B: *Material = undefined;

const Storage = struct {
    air: MaterialTransparent,
    grassMaterial: Material,
    ground: Material,
    wood: Material,
    rock: Material,
    iron: Material,
    water: MaterialLiquid,
    lava: MaterialLiquid,
    leaves: Material,
    plants: MaterialLogic,
    sponge: Material,
    cloth: Material,
    fire: MaterialTransparent,
    sand: Material,
    circuits: MaterialLogic,
    glass: Material,
    tnt: Material,
    field_4262_q: Material,
    ice: Material,
    snow: MaterialLogic,
    builtSnow: Material,
    cactus: Material,
    clay: Material,
    pumpkin: Material,
    portal: MaterialPortal,
    cakeMaterial: Material,
    field_31068_A: Material,
    field_31067_B: Material,
};

var storage: Storage = undefined;

kind: Kind,
can_burn: bool = false,
ground_cover: bool = false,
is_opaque: bool = false, // java: isOpaque, set by setIsTranslucent
material_map_color: *MapColor,
can_harvest: bool = true,
mobility_flag: i32 = 0,

/// java: Material.<clinit>()V
pub fn clinit() void {
    MapColor.clinit();
    const s = &storage;
    s.air = .init(&MapColor.airColor);
    air = &s.air.base;
    s.grassMaterial = .init(.plain, &MapColor.grassColor);
    grassMaterial = &s.grassMaterial;
    s.ground = .init(.plain, &MapColor.dirtColor);
    ground = &s.ground;
    s.wood = .init(.plain, &MapColor.woodColor);
    wood = s.wood.setBurning();
    s.rock = .init(.plain, &MapColor.stoneColor);
    rock = s.rock.setNoHarvest();
    s.iron = .init(.plain, &MapColor.ironColor);
    iron = s.iron.setNoHarvest();
    s.water = .init(&MapColor.waterColor);
    water = s.water.base.setNoPushMobility();
    s.lava = .init(&MapColor.tntColor);
    lava = s.lava.base.setNoPushMobility();
    s.leaves = .init(.plain, &MapColor.foliageColor);
    leaves = s.leaves.setBurning().setIsTranslucent().setNoPushMobility();
    s.plants = .init(&MapColor.foliageColor);
    plants = s.plants.base.setNoPushMobility();
    s.sponge = .init(.plain, &MapColor.clothColor);
    sponge = &s.sponge;
    s.cloth = .init(.plain, &MapColor.clothColor);
    cloth = s.cloth.setBurning();
    s.fire = .init(&MapColor.airColor);
    fire = s.fire.base.setNoPushMobility();
    s.sand = .init(.plain, &MapColor.sandColor);
    sand = &s.sand;
    s.circuits = .init(&MapColor.airColor);
    circuits = s.circuits.base.setNoPushMobility();
    s.glass = .init(.plain, &MapColor.airColor);
    glass = s.glass.setIsTranslucent();
    s.tnt = .init(.plain, &MapColor.tntColor);
    tnt = s.tnt.setBurning().setIsTranslucent();
    s.field_4262_q = .init(.plain, &MapColor.foliageColor);
    field_4262_q = s.field_4262_q.setNoPushMobility();
    s.ice = .init(.plain, &MapColor.iceColor);
    ice = s.ice.setIsTranslucent();
    s.snow = .init(&MapColor.snowColor);
    snow = s.snow.base.setIsGroundCover().setIsTranslucent().setNoHarvest().setNoPushMobility();
    s.builtSnow = .init(.plain, &MapColor.snowColor);
    builtSnow = s.builtSnow.setNoHarvest();
    s.cactus = .init(.plain, &MapColor.foliageColor);
    cactus = s.cactus.setIsTranslucent().setNoPushMobility();
    s.clay = .init(.plain, &MapColor.clayColor);
    clay = &s.clay;
    s.pumpkin = .init(.plain, &MapColor.foliageColor);
    pumpkin = s.pumpkin.setNoPushMobility();
    s.portal = .init(&MapColor.airColor);
    portal = s.portal.base.setImmovableMobility();
    s.cakeMaterial = .init(.plain, &MapColor.airColor);
    cakeMaterial = s.cakeMaterial.setNoPushMobility();
    s.field_31068_A = .init(.plain, &MapColor.clothColor);
    field_31068_A = s.field_31068_A.setNoHarvest().setNoPushMobility();
    s.field_31067_B = .init(.plain, &MapColor.stoneColor);
    field_31067_B = s.field_31067_B.setImmovableMobility();
}

// The subclasses call this as `super(var1)`; `kind` names the concrete class for virtual calls.
/// java: Material.<init>(LMapColor;)V
pub fn init(kind: Kind, color: *MapColor) Material {
    return .{ .kind = kind, .material_map_color = color };
}

/// java: Material.getIsLiquid()Z
pub fn getIsLiquid(_: *Material) bool {
    return false;
}

/// java: Material.isSolid()Z
pub fn isSolid(_: *Material) bool {
    return true;
}

/// java: Material.getCanBlockGrass()Z
pub fn getCanBlockGrass(_: *Material) bool {
    return true;
}

/// java: Material.getIsSolid()Z
pub fn getIsSolid(_: *Material) bool {
    return true;
}

/// java: Material.setIsTranslucent()LMaterial;
pub fn setIsTranslucent(self: *Material) *Material {
    self.is_opaque = true;
    return self;
}

/// java: Material.setNoHarvest()LMaterial;
pub fn setNoHarvest(self: *Material) *Material {
    self.can_harvest = false;
    return self;
}

/// java: Material.setBurning()LMaterial;
pub fn setBurning(self: *Material) *Material {
    self.can_burn = true;
    return self;
}

/// java: Material.getBurning()Z
pub fn getBurning(self: *Material) bool {
    return self.can_burn;
}

/// java: Material.setIsGroundCover()LMaterial;
pub fn setIsGroundCover(self: *Material) *Material {
    self.ground_cover = true;
    return self;
}

/// java: Material.getIsGroundCover()Z
pub fn getIsGroundCover(self: *Material) bool {
    return self.ground_cover;
}

/// java: Material.getIsTranslucent()Z
pub fn getIsTranslucent(self: *Material) bool {
    return if (self.is_opaque) false else oop.virtual(Material, "getIsSolid", self, .{});
}

/// java: Material.getIsHarvestable()Z
pub fn getIsHarvestable(self: *Material) bool {
    return self.can_harvest;
}

/// java: Material.getMaterialMobility()I
pub fn getMaterialMobility(self: *Material) i32 {
    return self.mobility_flag;
}

/// java: Material.setNoPushMobility()LMaterial;
pub fn setNoPushMobility(self: *Material) *Material {
    self.mobility_flag = 1;
    return self;
}

/// java: Material.setImmovableMobility()LMaterial;
pub fn setImmovableMobility(self: *Material) *Material {
    self.mobility_flag = 2;
    return self;
}
