const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const gpa = std.testing.allocator;
const oop = java.oop;
const Fx = mc.TextureFX;

fn hashInts(r: *const fixture.Record, values: []const i32) !void {
    try r.expectHashBytes(0, std.mem.sliceAsBytes(values));
}

fn spawn(ptr: *anyopaque) mc.ChunkCoordinates {
    const point: *mc.ChunkCoordinates = @ptrCast(@alignCast(ptr));
    return point.*;
}

var celestial: f32 = 0;

fn celestialAngle(_: i64, _: f32) f32 {
    return celestial;
}

test "the animated textures tick as in b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    mc.Block.blocksList = @splat(null);
    mc.Material.clinit();
    mc.Blocks.clinit();
    const kept = java.Math.random_source;
    defer java.Math.random_source = kept;

    var point: mc.ChunkCoordinates = .{};
    var vtable: mc.World.SpawnHooks.VTable = undefined;
    vtable.getSpawnPoint = spawn;
    var provider: mc.WorldProvider = .init(gpa, .surface);
    defer provider.deinit();
    provider.celestial_angle = celestialAngle;
    var info: mc.WorldInfo = .{ .gpa = gpa };
    var world: mc.World = .{ .rand = .init(0), .provider = &provider, .world_info = &info, .spawn_hooks = .{ .ptr = &point, .vtable = &vtable } };
    var player: mc.EntityPlayer = undefined;
    const body = oop.cast(mc.Entity, &player);
    var minecraft: mc.Minecraft = .{};
    minecraft.the_player = &player;

    const fx = try gpa.create(mc.Minecraft.TextureEffects);
    defer gpa.destroy(fx);
    var current: *Fx = undefined;

    var it = fixture.iter(@embedFile("fixtures/TextureFX.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("seed")) {
            java.Math.random_source = .init(r.arg(i64, 0));
        } else if (r.is("new")) {
            const kind = r.arg([]const u8, 0);
            if (std.mem.eql(u8, kind, "lava")) {
                fx.lava = .init();
                current = &fx.lava.base;
            } else if (std.mem.eql(u8, kind, "water")) {
                fx.water = .init();
                current = &fx.water.base;
            } else if (std.mem.eql(u8, kind, "portal")) {
                fx.portal = .init();
                current = &fx.portal.base;
            } else if (std.mem.eql(u8, kind, "waterFlow")) {
                fx.water_flow = .init();
                current = &fx.water_flow.base;
            } else if (std.mem.eql(u8, kind, "lavaFlow")) {
                fx.lava_flow = .init();
                current = &fx.lava_flow.base;
            } else if (std.mem.eql(u8, kind, "flames")) {
                const i = r.arg(i32, 1);
                fx.flames[@intCast(i)] = .init(i);
                current = &fx.flames[@intCast(i)].base;
            } else if (std.mem.eql(u8, kind, "compass")) {
                current = &fx.compass.base;
            } else {
                current = &fx.watch.base;
            }
            try r.expect(i32, 0, current.icon_index);
            try r.expect(i32, 1, current.tile_image);
            try r.expect(i32, 2, current.tile_size);
            try r.expectHashBytes(3, &current.image_data);
        } else if (r.is("tick")) {
            current.anaglyph_enabled = r.arg(bool, 0);
            oop.virtual(Fx, "onTick", current, .{});
            try r.expectHashBytes(0, &current.image_data);
        } else if (r.is("frames")) {
            try r.expectHashBytes(0, std.mem.asBytes(&fx.portal.portal_texture_data));
        } else if (r.is("icons")) {
            const which = r.arg([]const u8, 0);
            if (std.mem.eql(u8, which, "compass")) {
                fx.compass = try .init(gpa, &minecraft);
                try hashInts(r, &fx.compass.compass_icon_image_data);
            } else if (std.mem.eql(u8, which, "watch")) {
                fx.watch = try .init(gpa, &minecraft);
                try hashInts(r, &fx.watch.watch_icon_image_data);
            } else {
                try hashInts(r, &fx.watch.dial_image_data);
            }
        } else if (r.is("scene")) {
            minecraft.the_world = if (r.arg(bool, 0)) &world else null;
            body.pos_x = r.arg(f64, 1);
            body.pos_z = r.arg(f64, 2);
            body.rotation_yaw = r.arg(f32, 3);
            point = .init(r.arg(i32, 4), 64, r.arg(i32, 5));
            provider.is_nether = r.arg(bool, 6);
            celestial = r.arg(f32, 7);
        } else if (r.is("needle")) {
            const state: [2]f64 = if (current.kind == .TextureCompassFX) .{ fx.compass.field_4229_i, fx.compass.field_4228_j } else .{ fx.watch.field_4222_j, fx.watch.field_4221_k };
            try r.expect(f64, 0, state[0]);
            try r.expect(f64, 1, state[1]);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
