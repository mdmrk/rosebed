const std = @import("std");

const java = @import("java");

const Blocks = @import("../block/Blocks.zig");
const EnumCreatureType = @import("../world/EnumCreatureType.zig").EnumCreatureType;
const BiomeGenDesert = @import("BiomeGenDesert.zig");
const BiomeGenForest = @import("BiomeGenForest.zig");
const BiomeGenHell = @import("BiomeGenHell.zig");
const BiomeGenRainforest = @import("BiomeGenRainforest.zig");
const BiomeGenSky = @import("BiomeGenSky.zig");
const BiomeGenSwamp = @import("BiomeGenSwamp.zig");
const BiomeGenTaiga = @import("BiomeGenTaiga.zig");
const SpawnListEntry = @import("SpawnListEntry.zig");
const WorldGenBigTree = @import("WorldGenBigTree.zig");
const WorldGenerator = @import("WorldGenerator.zig");
const WorldGenForest = @import("WorldGenForest.zig");
const WorldGenTaiga1 = @import("WorldGenTaiga1.zig");
const WorldGenTaiga2 = @import("WorldGenTaiga2.zig");
const WorldGenTrees = @import("WorldGenTrees.zig");

const BiomeGenBase = @This();

pub const Kind = enum {
    plain,
    desert,
    swamp,
    rainforest,
    forest,
    taiga,
    hell,
    sky,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => BiomeGenBase,
            .desert => BiomeGenDesert,
            .swamp => BiomeGenSwamp,
            .rainforest => BiomeGenRainforest,
            .forest => BiomeGenForest,
            .taiga => BiomeGenTaiga,
            .hell => BiomeGenHell,
            .sky => BiomeGenSky,
        };
    }
};

// What getRandomWorldGenForTrees hands out, by value where Java allocates.
pub const Trees = union(enum) {
    big: WorldGenBigTree,
    trees: WorldGenTrees,
    forest: WorldGenForest,
    taiga1: WorldGenTaiga1,
    taiga2: WorldGenTaiga2,

    pub fn create(comptime tag: std.meta.Tag(Trees)) Trees {
        var result = @unionInit(Trees, @tagName(tag), undefined);
        @field(result, @tagName(tag)).init();
        return result;
    }

    pub fn generator(self: *Trees) *WorldGenerator {
        switch (self.*) {
            inline else => |*tree| return &tree.base,
        }
    }
};

pub const default_monsters = [_]SpawnListEntry{
    .init(.spider, 10),
    .init(.zombie, 10),
    .init(.skeleton, 10),
    .init(.creeper, 10),
    .init(.slime, 10),
};
pub const default_creatures = [_]SpawnListEntry{
    .init(.sheep, 12),
    .init(.pig, 10),
    .init(.chicken, 10),
    .init(.cow, 8),
};
// The creature list of the forest and the taiga.
pub const wolf_creatures = default_creatures ++ [_]SpawnListEntry{.init(.wolf, 2)};
pub const default_water_creatures = [_]SpawnListEntry{.init(.squid, 10)};

var storage: struct {
    rainforest: BiomeGenRainforest,
    swampland: BiomeGenSwamp,
    seasonalForest: BiomeGenBase,
    forest: BiomeGenForest,
    savanna: BiomeGenDesert,
    shrubland: BiomeGenBase,
    taiga: BiomeGenTaiga,
    desert: BiomeGenDesert,
    plains: BiomeGenDesert,
    iceDesert: BiomeGenDesert,
    tundra: BiomeGenBase,
    hell: BiomeGenHell,
    sky: BiomeGenSky,
} = undefined;

pub var rainforest: *BiomeGenBase = undefined;
pub var swampland: *BiomeGenBase = undefined;
pub var seasonalForest: *BiomeGenBase = undefined;
pub var forest: *BiomeGenBase = undefined;
pub var savanna: *BiomeGenBase = undefined;
pub var shrubland: *BiomeGenBase = undefined;
pub var taiga: *BiomeGenBase = undefined;
pub var desert: *BiomeGenBase = undefined;
pub var plains: *BiomeGenBase = undefined;
pub var iceDesert: *BiomeGenBase = undefined;
pub var tundra: *BiomeGenBase = undefined;
pub var hell: *BiomeGenBase = undefined;
pub var sky: *BiomeGenBase = undefined;

var biomeLookupTable: [4096]*BiomeGenBase = undefined;

kind: Kind,
biome_name: []const u8 = "",
color: i32 = 0,
top_block: i8 = @intCast(Blocks.id.grass),
filler_block: i8 = @intCast(Blocks.id.dirt),
field_6502_q: i32 = 5169201,
spawnable_monster_list: []const SpawnListEntry = &default_monsters,
spawnable_creature_list: []const SpawnListEntry = &default_creatures,
spawnable_water_creature_list: []const SpawnListEntry = &default_water_creatures,
enable_snow: bool = false,
enable_rain: bool = true,

/// java: BiomeGenBase.<clinit>()V
pub fn clinit() void {
    const s = &storage;
    s.rainforest.init();
    rainforest = s.rainforest.base.setColor(588342).setBiomeName("Rainforest").setFoliageColor(2094168);
    s.swampland.init();
    swampland = s.swampland.base.setColor(522674).setBiomeName("Swampland").setFoliageColor(9154376);
    s.seasonalForest.init();
    seasonalForest = s.seasonalForest.setColor(10215459).setBiomeName("Seasonal Forest");
    s.forest.init();
    forest = s.forest.base.setColor(353825).setBiomeName("Forest").setFoliageColor(5159473);
    s.savanna.init();
    savanna = s.savanna.base.setColor(14278691).setBiomeName("Savanna");
    s.shrubland.init();
    shrubland = s.shrubland.setColor(10595616).setBiomeName("Shrubland");
    s.taiga.init();
    taiga = s.taiga.base.setColor(3060051).setBiomeName("Taiga").setEnableSnow().setFoliageColor(8107825);
    s.desert.init();
    desert = s.desert.base.setColor(16421912).setBiomeName("Desert").setDisableRain();
    s.plains.init();
    plains = s.plains.base.setColor(16767248).setBiomeName("Plains");
    s.iceDesert.init();
    iceDesert = s.iceDesert.base.setColor(16772499).setBiomeName("Ice Desert").setEnableSnow().setDisableRain().setFoliageColor(12899129);
    s.tundra.init();
    tundra = s.tundra.setColor(5762041).setBiomeName("Tundra").setEnableSnow().setFoliageColor(12899129);
    s.hell.init();
    hell = s.hell.base.setColor(16711680).setBiomeName("Hell").setDisableRain();
    s.sky.init();
    sky = s.sky.base.setColor(8421631).setBiomeName("Sky").setDisableRain();
    generateBiomeLookup();
}

/// java: BiomeGenBase.<init>()V
pub fn init(self: *BiomeGenBase) void {
    self.* = .{ .kind = .plain };
}

/// java: BiomeGenBase.setDisableRain()LBiomeGenBase;
fn setDisableRain(self: *BiomeGenBase) *BiomeGenBase {
    self.enable_rain = false;
    return self;
}

/// java: BiomeGenBase.generateBiomeLookup()V
pub fn generateBiomeLookup() void {
    for (0..64) |i| {
        for (0..64) |j| {
            biomeLookupTable[i + j * 64] = getBiome(@as(f32, @floatFromInt(i)) / 63.0, @as(f32, @floatFromInt(j)) / 63.0);
        }
    }

    desert.filler_block = @intCast(Blocks.id.sand);
    desert.top_block = desert.filler_block;
    iceDesert.filler_block = @intCast(Blocks.id.sand);
    iceDesert.top_block = iceDesert.filler_block;
}

/// java: BiomeGenBase.getRandomWorldGenForTrees(Ljava/util/Random;)LWorldGenerator;
pub fn getRandomWorldGenForTrees(_: *BiomeGenBase, rand: *java.Random) Trees {
    return if (rand.nextIntBound(10) == 0) .create(.big) else .create(.trees);
}

/// java: BiomeGenBase.setEnableSnow()LBiomeGenBase;
fn setEnableSnow(self: *BiomeGenBase) *BiomeGenBase {
    self.enable_snow = true;
    return self;
}

/// java: BiomeGenBase.setBiomeName(Ljava/lang/String;)LBiomeGenBase;
fn setBiomeName(self: *BiomeGenBase, name: []const u8) *BiomeGenBase {
    self.biome_name = name;
    return self;
}

/// java: BiomeGenBase.func_4124_a(I)LBiomeGenBase;
fn setFoliageColor(self: *BiomeGenBase, value: i32) *BiomeGenBase {
    self.field_6502_q = value;
    return self;
}

/// java: BiomeGenBase.setColor(I)LBiomeGenBase;
fn setColor(self: *BiomeGenBase, value: i32) *BiomeGenBase {
    self.color = value;
    return self;
}

/// java: BiomeGenBase.getBiomeFromLookup(DD)LBiomeGenBase;
pub fn getBiomeFromLookup(temperature: f64, humidity: f64) *BiomeGenBase {
    const i = java.int.d2i(temperature * 63.0);
    const j = java.int.d2i(humidity * 63.0);
    return biomeLookupTable[@intCast(i +% j *% 64)];
}

/// java: BiomeGenBase.getBiome(FF)LBiomeGenBase;
pub fn getBiome(t: f32, h_in: f32) *BiomeGenBase {
    const h = h_in * t;
    return if (t < 0.1) tundra else if (h < 0.2) (if (t < 0.5) tundra else if (t < 0.95) savanna else desert) else if (h > 0.5 and t < 0.7) swampland else if (t < 0.5) taiga else if (t < 0.97) (if (h < 0.35) shrubland else forest) else if (h < 0.45) plains else if (h < 0.9) seasonalForest else rainforest;
}

/// java: BiomeGenBase.getSkyColorByTemp(F)I
pub fn getSkyColorByTemp(_: *BiomeGenBase, temperature: f32) i32 {
    var t = temperature / 3.0;
    if (t < -1.0) {
        t = -1.0;
    }

    if (t > 1.0) {
        t = 1.0;
    }

    return hsbColor(@as(f32, 224.0) / 360.0 - t * 0.05, 0.5 + t * 0.1, 1.0);
}

// java.awt.Color.getHSBColor(h, s, b).getRGB() for a saturation that is not zero.
fn hsbColor(hue: f32, s: f32, b: f32) i32 {
    const h = (hue - @floor(hue)) * 6.0;
    const f = h - @floor(h);
    const p = b * (1.0 - s);
    const q = b * (1.0 - s * f);
    const t = b * (1.0 - s * (1.0 - f));
    const rgb: [3]f32 = switch (java.int.f2i(h)) {
        0 => .{ b, t, p },
        1 => .{ q, b, p },
        2 => .{ p, b, t },
        3 => .{ p, q, b },
        4 => .{ t, p, b },
        5 => .{ b, p, q },
        else => .{ 0, 0, 0 },
    };
    const red = java.int.f2i(rgb[0] * 255.0 + 0.5);
    const green = java.int.f2i(rgb[1] * 255.0 + 0.5);
    const blue = java.int.f2i(rgb[2] * 255.0 + 0.5);
    return @as(i32, @bitCast(@as(u32, 0xff000000))) | java.int.ishl(red, 16) | java.int.ishl(green, 8) | blue;
}

/// java: BiomeGenBase.getSpawnableList(LEnumCreatureType;)Ljava/util/List;
pub fn getSpawnableList(self: *const BiomeGenBase, creature_type: EnumCreatureType) []const SpawnListEntry {
    return switch (creature_type) {
        .monster => self.spawnable_monster_list,
        .creature => self.spawnable_creature_list,
        .water_creature => self.spawnable_water_creature_list,
    };
}

/// java: BiomeGenBase.getEnableSnow()Z
pub fn getEnableSnow(self: *const BiomeGenBase) bool {
    return self.enable_snow;
}

/// java: BiomeGenBase.canSpawnLightningBolt()Z
pub fn canSpawnLightningBolt(self: *const BiomeGenBase) bool {
    return if (self.enable_snow) false else self.enable_rain;
}
