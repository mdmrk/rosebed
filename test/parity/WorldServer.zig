const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const World = mc.World;
const Entity = mc.Entity;
const EntityPlayerMP = mc.ItemInWorldManager.EntityPlayerMP;
const Packet = mc.Packet3Chat.Base;
const gpa = std.testing.allocator;

var events: std.Io.Writer.Allocating = undefined;

fn note(comptime fmt: []const u8, args: anytype) void {
    events.writer.print(fmt ++ "\n", args) catch @panic("OOM");
}

fn send(p: *anyopaque, packet: *Packet) anyerror!void {
    const who: *EntityPlayerMP = @ptrCast(@alignCast(p));
    var bytes: std.Io.Writer.Allocating = .init(gpa);
    defer bytes.deinit();
    try mc.Packet.writePacket(packet, &bytes.writer);
    note("send|{d}|{x}", .{ oop.cast(Entity, &who.base).entity_id - 1, bytes.written() });
}

fn check(r: *const fixture.Record) !void {
    var buf: [8192]i8 = undefined;
    try std.testing.expectEqualStrings(@ptrCast(fixture.parseArray(i8, r.rets[0], &buf)), events.written());
    events.clearRetainingCapacity();
}

const places = [_][4]f64{
    .{ 0, 64, 0, 0 },  .{ 63.9, 64, 0, 0 }, .{ 64, 64, 0, 0 },  .{ 0, 64, -100, 0 },
    .{ 0, 64, 0, -1 }, .{ 500, 64, 0, 0 },  .{ 513, 64, 0, 0 },
};

fn noChunk(_: *anyopaque, _: i32, _: i32) bool {
    return false;
}

test "WorldServer and WorldManager behave as b1.7.3's" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    events = .init(gpa);
    defer events.deinit();

    mc.Material.clinit();
    const saved_blocks = mc.Block.blocksList;
    defer mc.Block.blocksList = saved_blocks;
    mc.Block.blocksList = @splat(null);
    mc.Blocks.clinit();

    var players: [places.len]EntityPlayerMP = undefined;
    var manager: mc.ServerConfigurationManager = undefined;
    var server: mc.MinecraftServer = .{ .config_manager = &manager };
    manager = .{ .gpa = gpa, .mc_server = &server };
    defer manager.player_entities.deinit(gpa);
    defer manager.ops.deinit(gpa);
    _ = try manager.ops.add(gpa, "admin");
    for (&players, places, 0..) |*p, at, i| {
        p.* = .{ .player_net_server_handler = .{ .ptr = p, .sendPacketFn = send } };
        p.base.dimension = @intFromFloat(at[3]);
        const e = oop.cast(Entity, &p.base);
        e.entity_id = @intCast(i + 1);
        e.pos_x = at[0];
        e.pos_y = at[1];
        e.pos_z = at[2];
        try manager.player_entities.append(gpa, p);
    }

    var provider: mc.WorldProvider = .init(gpa, .surface);
    var info: mc.WorldInfo = try .initSeed(gpa, 0, "w");
    defer info.deinit();
    var chunks_vtable: mc.IChunkProvider.VTable = undefined;
    chunks_vtable.chunkExists = noChunk;
    var chunks: u8 = 0;

    var world: mc.WorldServer = .{
        .base = .{ .kind = .server, .gpa = gpa, .rand = .init(5), .provider = &provider, .world_info = &info, .chunk_provider = .{ .ptr = &chunks, .vtable = &chunks_vtable } },
        .mc_server = &server,
        .field_20912_e = try .init(gpa),
    };
    defer {
        world.field_20912_e.deinit(gpa);
        world.base.weather_effects.deinit(gpa);
        world.base.loaded_tile_entity_list.deinit(gpa);
    }
    const base = &world.base;
    var access: mc.WorldManager = .init(&server, &world);

    var tiles: std.ArrayList(*mc.TileEntitySign) = .empty;
    defer {
        for (tiles.items) |t| t.base.destroy(gpa);
        tiles.deinit(gpa);
    }
    var bolts: std.ArrayList(*mc.EntityLightningBolt) = .empty;
    defer {
        for (bolts.items) |b| oop.cast(Entity, b).gpa.destroy(b);
        bolts.deinit(gpa);
    }
    var pigs: [4]*mc.EntityPig = undefined;
    const ids = [_]i32{ 5, 21, 5, -7 };
    for (&pigs, ids) |*pig, id| {
        pig.* = mc.EntityPig.init(base);
        oop.cast(Entity, pig.*).entity_id = id;
    }
    defer for (pigs) |pig| {
        const e = oop.cast(Entity, pig);
        e.deinit();
        e.gpa.destroy(pig);
    };

    var it = fixture.iter(@embedFile("fixtures/WorldServer.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("canMineBlock")) {
            info.setSpawn(r.arg(i32, 0), 64, r.arg(i32, 1));
            var buf: [32]i8 = undefined;
            var player: mc.EntityPlayer = .{};
            player.username = @ptrCast(fixture.parseArray(i8, r.args[4], &buf));
            try r.expect(bool, 0, oop.virtual(World, "func_6466_a", base, .{ &player, r.arg(i32, 2), 0, r.arg(i32, 3) }));
        } else if (r.is("tile")) {
            info.setSpawn(0, 64, 0);
            const t = try mc.TileEntitySign.init(gpa);
            t.base.x_coord = r.arg(i32, 0);
            t.base.y_coord = r.arg(i32, 1);
            t.base.z_coord = r.arg(i32, 2);
            try tiles.append(gpa, t);
            try base.loaded_tile_entity_list.append(gpa, &t.base);
        } else if (r.is("list")) {
            var box: [6]i32 = undefined;
            _ = fixture.parseArray(i32, r.args[0], &box);
            var found = try world.getTileEntityList(gpa, box[0], box[1], box[2], box[3], box[4], box[5]);
            defer found.deinit(gpa);
            var indexes: [64]i32 = undefined;
            for (found.items, indexes[0..found.items.len]) |t, *index| index.* = @intCast(std.mem.findScalar(*mc.TileEntity, base.loaded_tile_entity_list.items, t).?);
            var expected: [64]i32 = undefined;
            try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &expected), indexes[0..found.items.len]);
        } else if (r.is("weather")) {
            info.setThunderTime(1000);
            info.setRainTime(1000);
            info.setRaining(r.arg(bool, 1));
            base.prev_raining_strength = r.arg(f32, 0);
            base.raining_strength = r.arg(f32, 0);
            oop.virtual(World, "updateWeather", base, .{});
            try check(r);
        } else if (r.is("playNoteAt")) {
            oop.virtual(World, "playNoteAt", base, .{ r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4) });
            try check(r);
        } else if (r.is("playAuxSFX")) {
            const except = r.arg(i32, 0);
            const player: ?*mc.EntityPlayer = if (except < 0) null else &players[@intCast(except)].base;
            mc.IWorldAccess.from(mc.WorldManager, &access).playAuxSFX(player, r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5));
            try check(r);
        } else if (r.is("lightning")) {
            const bolt = mc.EntityLightningBolt.init(base, r.arg(f64, 1), r.arg(f64, 2), r.arg(f64, 3));
            try bolts.append(gpa, bolt);
            oop.cast(Entity, bolt).entity_id = r.arg(i32, 0);
            const added = oop.virtual(World, "addWeatherEffect", base, .{oop.cast(Entity, bolt)});
            try std.testing.expectEqual(r.arg(bool, 4), added);
            try check(r);
        } else if (r.is("skin")) {
            const entity = oop.cast(Entity, pigs[@intCast(r.arg(i32, 1))]);
            if (r.arg(i32, 0) == 0) {
                oop.virtual(World, "obtainEntitySkin", base, .{entity});
            } else {
                oop.virtual(World, "releaseEntitySkin", base, .{entity});
            }
            var found: [4]i32 = @splat(-1);
            for ([_]i32{ 5, 21, -7, 6 }, &found) |asked, *index| {
                const e = world.func_6158_a(asked);
                for (pigs, 0..) |pig, j| if (oop.cast(Entity, pig) == e) {
                    index.* = @intCast(j);
                };
            }
            var expected: [4]i32 = undefined;
            try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &expected), &found);
        } else if (r.is("update")) {
            server.spawn_peaceful_mobs = r.arg(i32, 0) == 1;
            const made: *Entity = switch (r.arg(i32, 1)) {
                0 => oop.cast(Entity, mc.EntityPig.init(base)),
                1 => oop.cast(Entity, mc.EntitySquid.init(base)),
                else => oop.cast(Entity, mc.EntityZombie.init(base)),
            };
            const other = mc.EntityPig.init(base);
            defer {
                const o = oop.cast(Entity, other);
                o.deinit();
                o.gpa.destroy(other);
            }
            made.pos_x = 5.0;
            made.last_tick_pos_x = 0.0;
            if (r.arg(i32, 2) == 1) made.ridden_by_entity = oop.cast(Entity, &players[0].base);
            if (r.arg(i32, 2) == 2) made.ridden_by_entity = oop.cast(Entity, other);
            if (r.arg(i32, 3) == 0) {
                oop.virtual(World, "updateEntityWithOptionalForce", base, .{ made, false });
            } else {
                world.func_12017_b(made, false);
            }
            try r.expect(bool, 0, made.is_dead);
            try r.expect(f64, 1, made.last_tick_pos_x);
            made.deinit();
            switch (r.arg(i32, 1)) {
                0 => made.gpa.destroy(oop.cast(mc.EntityPig, made)),
                1 => made.gpa.destroy(oop.cast(mc.EntitySquid, made)),
                else => made.gpa.destroy(oop.cast(mc.EntityZombie, made)),
            }
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
