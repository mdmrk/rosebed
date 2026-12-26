const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const World = mc.World;
const WorldClient = mc.WorldClient;
const Entity = mc.Entity;

const gpa = std.testing.allocator;
const entity_count = 14;

const Harness = struct {
    handler: WorldClient.NetClientHandler,
    storage: mc.MapStorage,
    world: *WorldClient = undefined,
    entities: [entity_count]Entity = @splat(.{}),
    log: std.Io.Writer.Allocating,
    /// The provider's own table, but no chunk exists.
    missing: mc.IChunkProvider.VTable = undefined,

    fn create(seed: i64, dimension: i32) !*Harness {
        const self = try gpa.create(Harness);
        self.* = .{
            .handler = .{ .gpa = gpa, .io = std.testing.io, .mc = undefined, .net_manager = undefined, .rand = .init(0), .field_28118_b = undefined, .overrides = &.{ .processReadPackets = processReadPackets, .func_28117_a = send } },
            .storage = .init(gpa, std.testing.io, null),
            .log = .init(gpa),
        };
        self.handler.field_28118_b = &self.storage;
        self.world = try WorldClient.init(gpa, std.testing.io, &self.handler, seed, dimension);
        return self;
    }

    fn destroy(self: *Harness) void {
        for (&self.entities) |*e| e.deinit();
        self.world.deinit();
        self.storage.deinit();
        self.log.deinit();
        gpa.destroy(self);
    }

    fn print(self: *Harness, comptime format: []const u8, args: anytype) void {
        self.log.writer.print(format, args) catch @panic("OOM");
    }

    fn processReadPackets(handler: *WorldClient.NetClientHandler) anyerror!void {
        const self: *Harness = @alignCast(@fieldParentPtr("handler", handler));
        self.print("P;", .{});
    }

    fn send(handler: *WorldClient.NetClientHandler, packet: *mc.Packet255KickDisconnect.Base) void {
        const self: *Harness = @alignCast(@fieldParentPtr("handler", handler));
        const kick: *mc.Packet255KickDisconnect = @alignCast(@fieldParentPtr("base", packet));
        self.print("K {s};", .{kick.reason.?});
        packet.release();
    }

    fn nowhere(_: *anyopaque, _: i32, _: i32) bool {
        return false;
    }

    fn entityAt(self: *Harness, r: *const fixture.Record, i: usize) *Entity {
        return &self.entities[@intCast(r.arg(i32, i))];
    }

    fn tag(self: *Harness, entity: ?*const Entity) i32 {
        for (&self.entities, 0..) |*e, i| {
            if (e == entity) return @intCast(i);
        }
        return -1;
    }

    pub fn markBlockAndNeighborsNeedsUpdate(self: *Harness, x: i32, y: i32, z: i32) void {
        self.print("N {d} {d} {d};", .{ x, y, z });
    }
    pub fn markBlockRangeNeedsUpdate(self: *Harness, a: i32, b: i32, c: i32, d: i32, e: i32, f: i32) void {
        self.print("R {d} {d} {d} {d} {d} {d};", .{ a, b, c, d, e, f });
    }
    pub fn playSound(_: *Harness, _: []const u8, _: f64, _: f64, _: f64, _: f32, _: f32) void {}
    pub fn spawnParticle(_: *Harness, _: []const u8, _: f64, _: f64, _: f64, _: f64, _: f64, _: f64) void {}
    pub fn obtainEntitySkin(self: *Harness, e: *Entity) void {
        self.print("O {d};", .{self.tag(e)});
    }
    pub fn releaseEntitySkin(self: *Harness, e: *Entity) void {
        self.print("L {d};", .{self.tag(e)});
    }
    pub fn updateAllRenderers(self: *Harness) void {
        self.print("U;", .{});
    }
    pub fn playRecord(_: *Harness, _: ?[]const u8, _: i32, _: i32, _: i32) void {}
    pub fn doNothingWithTileEntity(_: *Harness, _: i32, _: i32, _: i32, _: *mc.TileEntity) void {}
    pub fn playAuxSFX(_: *Harness, _: ?*mc.EntityPlayer, _: i32, _: i32, _: i32, _: i32, _: i32) void {}
};

fn expectInts(r: *const fixture.Record, i: usize, actual: []const i32) !void {
    var buf: [4096]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[i], &buf), actual);
}

fn expectSet(h: *Harness, r: *const fixture.Record, i: usize, set: *WorldClient.EntitySet) !void {
    var buf: [64]i32 = undefined;
    var n: usize = 0;
    var it = set.iterator();
    while (it.next()) |node| : (n += 1) buf[n] = h.tag(node.key);
    try expectInts(r, i, buf[0..n]);
}

fn expectState(h: *Harness, r: *const fixture.Record) !void {
    const w = h.world;
    try r.expectHashBytes(0, h.log.written());
    h.log.clearRetainingCapacity();

    var queue: std.ArrayList(i32) = .empty;
    defer queue.deinit(gpa);
    for (w.field_1057_z.items) |e| {
        try queue.appendSlice(gpa, &.{ e.field_1202_a, e.field_1201_b, e.field_1207_c, e.field_1206_d, e.field_1205_e, e.field_1204_f });
    }
    try expectInts(r, 1, queue.items);
    try expectSet(h, r, 2, &w.field_20914_e);
    try expectSet(h, r, 3, &w.field_1053_f);

    var loaded: std.ArrayList(i32) = .empty;
    defer loaded.deinit(gpa);
    for (w.base.loaded_entity_list.items) |e| try loaded.append(gpa, h.tag(e));
    try expectInts(r, 4, loaded.items);

    var dead: [entity_count]i32 = undefined;
    for (&h.entities, &dead) |*e, *d| d.* = @intFromBool(e.is_dead);
    try expectInts(r, 5, &dead);
    try r.expect(i64, 6, w.base.getWorldTime());
    try r.expect(i32, 7, w.base.skylight_subtracted);
}

test "the client world behaves as b1.7.3's over its own chunks" {
    try check(@embedFile("fixtures/WorldClient.tsv"));
}

test "the client world behaves as b1.7.3's where no game takes it" {
    try check(@embedFile("fixtures/WorldClientEdges.tsv"));
}

fn check(records: []const u8) !void {
    mc.Material.clinit();
    // Other tests leave their own blocks in the tables.
    mc.Block.blocksList = @splat(null);
    mc.Block.tickOnLoad = @splat(false);
    mc.Block.opaqueCubeLookup = @splat(false);
    mc.Block.isBlockContainer = @splat(false);
    mc.Block.lightOpacity = @splat(0);
    mc.Block.canBlockGrass = @splat(false);
    mc.Block.lightValue = @splat(0);
    mc.Block.requiresSelfNotify = @splat(false);
    mc.Blocks.clinit();
    mc.BiomeGenBase.clinit();

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var harness: ?*Harness = null;
    defer if (harness) |h| h.destroy();

    var it = fixture.iter(records);
    while (it.next()) |rec| {
        errdefer std.debug.print("WorldClient, line {d}: {s}\n", .{ rec.line, rec.method });
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            if (harness) |h| h.destroy();
            harness = null;
            harness = try Harness.create(r.arg(i64, 0), r.arg(i32, 1));
            const world = &harness.?.world.base;
            const spawn = world.getSpawnPoint();
            try r.expect(i32, 0, spawn.x);
            try r.expect(i32, 1, spawn.y);
            try r.expect(i32, 2, spawn.z);
            try r.expect(i64, 3, world.getWorldTime());
            try r.expect(i32, 4, world.skylight_subtracted);
            var name: [64]u8 = undefined;
            const made = world.func_21119_g();
            @memcpy(name[0..made.len], made);
            std.mem.replaceScalar(u8, name[0..made.len], ' ', '_');
            try std.testing.expectEqualStrings(r.rets[5]["s:".len..], name[0..made.len]);
            try std.testing.expect(world.map_storage.? == &harness.?.storage);
            continue;
        }

        const h = harness.?;
        const w = h.world;
        // Calls through World, as the rest of the game makes them.
        const world = &w.base;
        if (r.is("access")) {
            for (&h.entities, 0..) |*e, k| {
                e.init(.plain, world);
                e.entity_id = 100 + @as(i32, @intCast(k));
                e.pos_x = @floatFromInt(@as(i32, @intCast(k)) * 3 - 20);
                e.pos_y = 64.0;
                e.pos_z = @floatFromInt(20 - @as(i32, @intCast(k)) * 4);
            }
            world.addWorldAccess(.from(Harness, h));
        } else if (r.is("doPreChunk")) {
            try w.doPreChunk(r.arg(i32, 0), r.arg(i32, 1), r.arg(bool, 2));
        } else if (r.is("state")) {
            try expectState(h, r);
        } else if (r.is("block")) {
            const x = r.arg(i32, 0);
            const y = r.arg(i32, 1);
            const z = r.arg(i32, 2);
            try r.expect(i32, 0, world.getBlockId(x, y, z));
            try r.expect(i32, 1, world.getBlockMetadata(x, y, z));
        } else if (r.is("setBlock")) {
            try r.expect(bool, 0, world.setBlock(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3)));
        } else if (r.is("setBlockMetadata")) {
            try r.expect(bool, 0, world.setBlockMetadata(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3)));
        } else if (r.is("setBlockAndMetadata")) {
            try r.expect(bool, 0, world.setBlockAndMetadata(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4)));
        } else if (r.is("setBlockWithNotify")) {
            try r.expect(bool, 0, world.setBlockWithNotify(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3)));
        } else if (r.is("func_714_c")) {
            try r.expect(bool, 0, w.func_714_c(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4)));
        } else if (r.is("func_711_c")) {
            w.func_711_c(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5));
        } else if (r.is("tick")) {
            var n = r.arg(i32, 0);
            while (n > 0) : (n -= 1) try world.tick();
        } else if (r.is("func_712_a")) {
            w.func_712_a(r.arg(i32, 0), h.entityAt(r, 1));
        } else if (r.is("func_709_b")) {
            try r.expect(i32, 0, h.tag(w.func_709_b(r.arg(i32, 0))));
        } else if (r.is("removeEntityFromWorld")) {
            try r.expect(i32, 0, h.tag(w.removeEntityFromWorld(r.arg(i32, 0))));
        } else if (r.is("entityJoinedWorld")) {
            try r.expect(bool, 0, world.entityJoinedWorld(h.entityAt(r, 0)));
        } else if (r.is("setEntityDead")) {
            world.setEntityDead(h.entityAt(r, 0));
        } else if (r.is("releaseEntitySkin")) {
            const e = h.entityAt(r, 0);
            if (r.arg(bool, 1)) {
                for (world.loaded_entity_list.items, 0..) |other, i| {
                    if (e.equals(other)) {
                        _ = world.loaded_entity_list.orderedRemove(i);
                        break;
                    }
                }
            }
            oop.virtual(World, "releaseEntitySkin", world, .{e});
        } else if (r.is("obtainEntitySkin")) {
            oop.virtual(World, "obtainEntitySkin", world, .{h.entityAt(r, 0)});
        } else if (r.is("updateWeather")) {
            world.worldInfo().setRaining(r.arg(bool, 0));
            world.worldInfo().setThundering(r.arg(bool, 1));
            world.field_27168_f = r.arg(i32, 2);
            var n = r.arg(i32, 3);
            while (n > 0) : (n -= 1) oop.virtual(World, "updateWeather", world, .{});
            try r.expect(f32, 0, world.prev_raining_strength);
            try r.expect(f32, 1, world.raining_strength);
            try r.expect(f32, 2, world.prev_thundering_strength);
            try r.expect(f32, 3, world.thundering_strength);
            try r.expect(i32, 4, world.field_27168_f);
        } else if (r.is("weather")) {
            const info = world.worldInfo();
            info.setRaining(r.arg(bool, 0));
            info.setThundering(r.arg(bool, 1));
            world.field_27168_f = r.arg(i32, 2);
            world.prev_raining_strength = 0.25;
            world.raining_strength = r.arg(f32, 3);
            world.prev_thundering_strength = 0.75;
            world.thundering_strength = r.arg(f32, 4);
            oop.virtual(World, "updateWeather", world, .{});
            try r.expect(f32, 0, world.prev_raining_strength);
            try r.expect(f32, 1, world.raining_strength);
            try r.expect(f32, 2, world.prev_thundering_strength);
            try r.expect(f32, 3, world.thundering_strength);
            try r.expect(i32, 4, world.field_27168_f);
            try r.expect(i32, 5, info.getRainTime());
            try r.expect(i32, 6, info.getThunderTime());
        } else if (r.is("exists")) {
            const provider = &world.chunk_provider.?;
            if (r.arg(bool, 0)) {
                provider.* = w.field_20915_c.?.iface();
            } else {
                h.missing = provider.vtable.*;
                h.missing.chunkExists = Harness.nowhere;
                provider.vtable = &h.missing;
            }
        } else if (r.is("noops")) {
            world.setSpawnLocation();
            world.scheduleBlockUpdate(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4));
            oop.virtual(World, "updateBlocksAndPlayCaveSounds", world, .{});
            try r.expect(bool, 0, oop.virtual(World, "TickUpdates", world, .{r.n_args < 6 or r.arg(bool, 5)}));
            const spawn = world.getSpawnPoint();
            try r.expect(i32, 1, spawn.x);
            try r.expect(i32, 2, spawn.y);
            try r.expect(i32, 3, spawn.z);
        } else if (r.is("sendQuittingDisconnectingPacket")) {
            world.sendQuittingDisconnectingPacket();
        } else if (r.is("setWorldTime")) {
            world.setWorldTime(r.arg(i64, 0));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
