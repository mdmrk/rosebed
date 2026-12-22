const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Manager = mc.WorldChunkManager;
const Biome = Manager.BiomeGenBase;

// The order the fixtures number the biomes in.
pub fn biomeAt(i: i32) *Biome {
    const all = [_]*Biome{ Biome.rainforest, Biome.swampland, Biome.seasonalForest, Biome.forest, Biome.savanna, Biome.shrubland, Biome.taiga, Biome.desert, Biome.plains, Biome.iceDesert, Biome.tundra, Biome.hell, Biome.sky };
    return all[@intCast(i)];
}

fn biomeId(b: *Biome) i32 {
    var i: i32 = 0;
    while (biomeAt(i) != b) i += 1;
    return i;
}

test "climate and biomes are those of b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    Biome.clinit();

    var plain: Manager = .initEmpty(gpa, .plain);
    defer plain.deinit();
    var hell: mc.WorldChunkManagerHell = .init(gpa, Biome.hell, 0, 0);
    defer hell.base.deinit();
    var manager: *Manager = &plain;
    var temps: ?[]f64 = null;
    defer if (temps) |t| gpa.free(t);

    var it = fixture.iter(@embedFile("fixtures/WorldChunkManager.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("lookup")) {
            var lookup: [4096]u8 = undefined;
            for (&lookup, 0..) |*id, i| {
                const t = (@as(f64, @floatFromInt(i % 64)) + 0.5) / 63.0;
                const h = (@as(f64, @floatFromInt(i / 64)) + 0.5) / 63.0;
                // The last row and column are past 1.0 and still truncate to 63.
                id.* = @intCast(biomeId(Biome.getBiomeFromLookup(t, h)));
            }
            try r.expectHashBytes(0, &lookup);
        } else if (r.is("plain")) {
            const world: mc.World = .{ .rand = .init(0), .random_seed = r.arg(i64, 0) };
            plain.deinit();
            plain.init(gpa, &world);
            manager = &plain;
            if (temps) |t| gpa.free(t);
            temps = null;
        } else if (r.is("hell")) {
            hell.base.deinit();
            hell = .init(gpa, biomeAt(r.arg(i32, 0)), r.arg(f64, 1), r.arg(f64, 2));
            manager = &hell.base;
            if (temps) |t| gpa.free(t);
            temps = null;
        } else if (r.is("getBiomes")) {
            const biomes = oop.virtual(Manager, "getBiomes", manager, .{ r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3) });
            var buf: [512]i32 = undefined;
            for (biomes, buf[0..biomes.len]) |b, *id| id.* = biomeId(b);
            var expected: [512]i32 = undefined;
            try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &expected), buf[0..biomes.len]);
            try r.expectHashDoubles(1, manager.temperature);
            try r.expectHashDoubles(2, manager.humidity);
        } else if (r.is("getTemperatures")) {
            temps = oop.virtual(Manager, "getTemperatures", manager, .{ temps, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3) });
            try r.expectHashDoubles(0, temps.?);
        } else if (r.is("getTemperature")) {
            try r.expect(f64, 0, oop.virtual(Manager, "getTemperature", manager, .{ r.arg(i32, 0), r.arg(i32, 1) }));
        } else if (r.is("getBiomeGenAt")) {
            try r.expect(i32, 0, biomeId(oop.virtual(Manager, "getBiomeGenAt", manager, .{ r.arg(i32, 0), r.arg(i32, 1) })));
        } else if (r.is("getBiomeGenAtChunkCoord")) {
            const chunk: mc.ChunkCoordIntPair = .init(r.arg(i32, 0), r.arg(i32, 1));
            try r.expect(i32, 0, biomeId(oop.virtual(Manager, "getBiomeGenAtChunkCoord", manager, .{chunk})));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
