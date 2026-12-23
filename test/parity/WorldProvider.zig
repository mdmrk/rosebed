const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Provider = mc.WorldProvider;
const Manager = mc.WorldChunkManager;
const Block = mc.Block;

const Column = struct {
    id: i32 = 0,

    fn getBlockId(p: *anyopaque, _: i32, y: i32, _: i32) i32 {
        const column: *Column = @ptrCast(@alignCast(p));
        return if (y <= 63) column.id else 0;
    }
};

test "the dimensions are those of b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    mc.Material.clinit();
    mc.Blocks.clinit();
    mc.BiomeGenBase.clinit();

    var column: Column = .{};
    var vtable: mc.World.Hooks.VTable = undefined;
    vtable.getBlockId = Column.getBlockId;

    var world: mc.World = .{ .rand = .init(0), .hooks = .{ .ptr = &column, .vtable = &vtable } };
    var provider: ?*Provider = null;
    defer if (provider) |p| p.destroy();

    var it = fixture.iter(@embedFile("fixtures/WorldProvider.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("getProviderForDimension")) {
            const made = try Provider.getProviderForDimension(gpa, r.arg(i32, 0));
            defer if (made) |p| p.destroy();
            try r.expect(i32, 0, if (made) |p| @as(i32, @backingInt(p.kind)) else -1);
        } else if (r.is("registerWorld")) {
            if (provider) |p| p.destroy();
            provider = null;
            world.random_seed = r.arg(i64, 0);
            const p = (try Provider.getProviderForDimension(gpa, r.arg(i32, 1))).?;
            provider = p;
            try p.registerWorld(&world);
            try r.expect(bool, 0, p.is_nether);
            try r.expect(bool, 1, p.is_hell_world);
            try r.expect(bool, 2, p.has_no_sky);
            try r.expect(i32, 3, p.world_type);
            for (p.light_brightness_table, 4..) |v, i| try r.expect(f32, i, v);
            // Twice, so that `destroy` has more than one generator to free.
            for (0..2) |_| _ = try oop.virtual(Provider, "getChunkProvider", p, .{});
            try std.testing.expectEqual(@backingInt(p.kind), @backingInt(std.meta.activeTag(p.generators.items[0])));
        } else if (r.is("chunkManager")) {
            const manager = provider.?.worldChunkMgr();
            const x = r.arg(i32, 0);
            const z = r.arg(i32, 1);
            try r.expect(f64, 0, oop.virtual(Manager, "getTemperature", manager, .{ x, z }));
            try std.testing.expectEqualStrings(r.ret([]const u8, 1), oop.virtual(Manager, "getBiomeGenAt", manager, .{ x, z }).biome_name);
        } else if (r.is("flags")) {
            const p = provider.?;
            try r.expect(bool, 0, oop.virtual(Provider, "canRespawnHere", p, .{}));
            try r.expect(bool, 1, oop.virtual(Provider, "func_28112_c", p, .{}));
            try r.expect(f32, 2, oop.virtual(Provider, "getCloudHeight", p, .{}));
        } else if (r.is("calculateCelestialAngle")) {
            try r.expect(f32, 0, oop.virtual(Provider, "calculateCelestialAngle", provider.?, .{ r.arg(i64, 0), r.arg(f32, 1) }));
        } else if (r.is("calcSunriseSunsetColors")) {
            const colors = oop.virtual(Provider, "calcSunriseSunsetColors", provider.?, .{ r.arg(f32, 0), 0.5 });
            try r.expect(bool, 0, colors != null);
            if (colors) |c| {
                for (c, 1..) |v, i| try r.expect(f32, i, v);
            }
        } else if (r.is("func_4096_a")) {
            const v = oop.virtual(Provider, "func_4096_a", provider.?, .{ r.arg(f32, 0), 0.5 });
            try r.expect(f64, 0, v.x_coord);
            try r.expect(f64, 1, v.y_coord);
            try r.expect(f64, 2, v.z_coord);
        } else if (r.is("canCoordinateBeSpawn")) {
            column.id = r.arg(i32, 0);
            try r.expect(bool, 0, oop.virtual(Provider, "canCoordinateBeSpawn", provider.?, .{ 3, -5 }));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
