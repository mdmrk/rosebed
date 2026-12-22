const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Biome = mc.BiomeGenBase;

// The order the fixture numbers the biomes in.
fn biomes() [13]*Biome {
    return .{ Biome.rainforest, Biome.swampland, Biome.seasonalForest, Biome.forest, Biome.savanna, Biome.shrubland, Biome.taiga, Biome.desert, Biome.plains, Biome.iceDesert, Biome.tundra, Biome.hell, Biome.sky };
}

fn biomeId(b: *Biome) i32 {
    for (biomes(), 0..) |biome, i| {
        if (biome == b) return @intCast(i);
    }
    unreachable;
}

const class_names = std.enums.EnumArray(mc.SpawnListEntry.EntityClass, []const u8).init(.{
    .spider = "Spider",
    .zombie = "Zombie",
    .skeleton = "Skeleton",
    .creeper = "Creeper",
    .slime = "Slime",
    .sheep = "Sheep",
    .pig = "Pig",
    .chicken = "Chicken",
    .cow = "Cow",
    .squid = "Squid",
    .wolf = "Wolf",
    .ghast = "Ghast",
    .pig_zombie = "PigZombie",
});

fn expectList(expected: []const u8, list: []const mc.SpawnListEntry) !void {
    var buf: [256]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    for (list, 0..) |e, i| {
        if (i > 0) try w.writeByte(',');
        try w.print("{s}:{d}", .{ class_names.get(e.entity_class), e.spawn_rarity_rate });
    }
    try std.testing.expectEqualStrings(expected, if (list.len == 0) "-" else w.buffered());
}

test "biomes are those of b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    Biome.clinit();

    var it = fixture.iter(@embedFile("fixtures/BiomeGenBase.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("fields")) {
            const b = biomes()[@intCast(r.arg(i32, 0))];
            var name: [32]u8 = undefined;
            const n = name[0..b.biome_name.len];
            _ = std.mem.replace(u8, b.biome_name, " ", "_", n);
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), n);
            try r.expect(i32, 1, b.color);
            try r.expect(i32, 2, b.top_block);
            try r.expect(i32, 3, b.filler_block);
            try r.expect(i32, 4, b.field_6502_q);
            try r.expect(bool, 5, b.getEnableSnow());
            try r.expect(bool, 6, b.canSpawnLightningBolt());
        } else if (r.is("getSpawnableList")) {
            const b = biomes()[@intCast(r.arg(i32, 0))];
            try expectList(r.ret([]const u8, 0), b.getSpawnableList(.monster));
            try expectList(r.ret([]const u8, 1), b.getSpawnableList(.creature));
            try expectList(r.ret([]const u8, 2), b.getSpawnableList(.water_creature));
        } else if (r.is("getSkyColorByTemp")) {
            const b = biomes()[@intCast(r.arg(i32, 0))];
            try r.expect(i32, 0, oop.virtual(Biome, "getSkyColorByTemp", b, .{r.arg(f32, 1)}));
        } else if (r.is("getRandomWorldGenForTrees")) {
            const b = biomes()[@intCast(r.arg(i32, 0))];
            var rand: java.Random = .init(r.arg(i64, 1));
            const tree = oop.virtual(Biome, "getRandomWorldGenForTrees", b, .{&rand});
            const class = switch (tree) {
                .big => "WorldGenBigTree",
                .trees => "WorldGenTrees",
                .forest => "WorldGenForest",
                .taiga1 => "WorldGenTaiga1",
                .taiga2 => "WorldGenTaiga2",
            };
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), class);
            try r.expect(i32, 1, rand.nextInt());
        } else if (r.is("getBiome")) {
            try r.expect(i32, 0, biomeId(Biome.getBiome(r.arg(f32, 0), r.arg(f32, 1))));
        } else if (r.is("getBiomeFromLookup")) {
            try r.expect(i32, 0, biomeId(Biome.getBiomeFromLookup(r.arg(f64, 0), r.arg(f64, 1))));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
