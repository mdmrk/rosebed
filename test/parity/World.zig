const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const AxisAlignedBB = mc.AxisAlignedBB;
const Chunk = mc.Chunk;
const Entity = mc.Entity;
const EntityPlayer = mc.EntityPlayer;
const Material = mc.Material;
const World = mc.World;

const gpa = std.testing.allocator;
// Chunks and the tile entities the blocks make share this one.
const smp = std.heap.smp_allocator;

fn celestialAngle(time: i64, partial: f32) f32 {
    return @as(f32, @floatFromInt(java.int.lrem(time, 24000))) / 24000.0 + partial * 0.001;
}

const Harness = struct {
    world: World,
    provider: mc.WorldProvider = .{ .celestial_angle = celestialAngle },
    manager: mc.WorldChunkManagerHell,
    info: mc.WorldInfo,
    chunks: [16]*Chunk = undefined,
    blank: *mc.EmptyChunk = undefined,
    log: std.ArrayList(u8) = .empty,
    probes: std.ArrayList(*Entity) = .empty,

    // The chunk provider.

    pub fn chunkExists(_: *Harness, x: i32, z: i32) bool {
        return x >= -2 and x < 2 and z >= -2 and z < 2;
    }
    pub fn provideChunk(h: *Harness, _: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
        return if (h.chunkExists(x, z)) h.chunks[@intCast((x + 2) * 4 + z + 2)] else &h.blank.base;
    }
    pub fn prepareChunk(h: *Harness, a: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
        return h.provideChunk(a, x, z);
    }
    pub fn populate(_: *Harness, _: mc.IChunkProvider, _: i32, _: i32) anyerror!void {}
    pub fn saveChunks(_: *Harness, _: bool, _: ?mc.IProgressUpdate) anyerror!bool {
        return true;
    }
    pub fn unload100OldestChunks(_: *Harness) anyerror!bool {
        return false;
    }
    pub fn canSave(_: *Harness) bool {
        return false;
    }
    pub fn makeString(_: *Harness) []const u8 {
        return "fake";
    }

    // The world access.

    fn note(h: *Harness, values: []const i32) void {
        for (values) |v| {
            var b: [4]u8 = undefined;
            std.mem.writeInt(i32, &b, v, .big);
            h.log.appendSlice(gpa, &b) catch @panic("OOM");
        }
    }
    fn noteD(h: *Harness, values: []const f64) void {
        for (values) |v| {
            var b: [8]u8 = undefined;
            const bits: u64 = if (std.math.isNan(v)) 0x7ff8000000000000 else @bitCast(v);
            std.mem.writeInt(u64, &b, bits, .big);
            h.log.appendSlice(gpa, &b) catch @panic("OOM");
        }
    }
    fn flag(h: *Harness, v: bool) void {
        h.note(&.{@intFromBool(v)});
    }

    pub fn markBlockAndNeighborsNeedsUpdate(h: *Harness, x: i32, y: i32, z: i32) void {
        h.note(&.{ 1, x, y, z });
    }
    pub fn markBlockRangeNeedsUpdate(h: *Harness, a: i32, b: i32, c: i32, d: i32, e: i32, f: i32) void {
        h.note(&.{ 2, a, b, c, d, e, f });
    }
    pub fn playSound(h: *Harness, name: []const u8, x: f64, y: f64, z: f64, volume: f32, pitch: f32) void {
        h.note(&.{ 3, java.string.hashCode(name) });
        h.noteD(&.{ x, y, z, volume, pitch });
    }
    pub fn spawnParticle(h: *Harness, name: []const u8, x: f64, y: f64, z: f64, a: f64, b: f64, c: f64) void {
        h.note(&.{ 4, java.string.hashCode(name) });
        // The smoke of hardening lava is placed with Math.random.
        if (std.mem.eql(u8, name, "largesmoke")) {
            h.noteD(&.{ y, a, b, c });
        } else h.noteD(&.{ x, y, z, a, b, c });
    }
    pub fn obtainEntitySkin(h: *Harness, e: *Entity) void {
        h.note(&.{ 5, e.entity_id });
    }
    pub fn releaseEntitySkin(h: *Harness, e: *Entity) void {
        h.note(&.{ 6, e.entity_id });
    }
    pub fn updateAllRenderers(h: *Harness) void {
        h.note(&.{7});
    }
    pub fn playRecord(h: *Harness, _: ?[]const u8, x: i32, y: i32, z: i32) void {
        h.note(&.{ 8, x, y, z });
    }
    pub fn doNothingWithTileEntity(h: *Harness, x: i32, y: i32, z: i32, _: *mc.TileEntity) void {
        h.note(&.{ 9, x, y, z });
    }
    pub fn playAuxSFX(h: *Harness, _: ?*EntityPlayer, a: i32, x: i32, y: i32, z: i32, d: i32) void {
        h.note(&.{ 10, a, x, y, z, d });
    }

    fn expectLog(h: *Harness, r: *const fixture.Record, i: usize) !void {
        try r.expectHashBytes(i, h.log.items);
        h.log.clearRetainingCapacity();
    }

    fn ids(h: *Harness, list: []const *Entity) void {
        h.note(&.{@intCast(list.len)});
        for (list) |e| h.note(&.{e.entity_id});
    }

    fn create(seed: i64, biome_index: i32) !*Harness {
        const h = try gpa.create(Harness);
        const biome = if (biome_index == 0) mc.BiomeGenBase.forest else mc.BiomeGenBase.taiga;
        h.* = .{
            .world = .{ .gpa = gpa, .rand = .init(seed) },
            .manager = .init(gpa, biome, if (biome_index == 0) 0.7 else 0.1, 0.5),
            .info = try .initSeed(gpa, seed, "w"),
        };
        for (&h.provider.light_brightness_table, 0..) |*v, i| v.* = @as(f32, @floatFromInt(i)) / 16.0;
        h.provider.world_chunk_mgr = &h.manager.base;
        const w = &h.world;
        w.world_info = &h.info;
        w.provider = &h.provider;
        w.field_9437_g = @as(i32, @truncate(seed)) *% 31;
        w.sound_counter = 3;
        w.spawn_hostile_mobs = false;
        w.spawn_peaceful_mobs = false;
        w.chunk_provider = .from(Harness, h);
        w.addWorldAccess(.from(Harness, h));

        var terrain: java.Random = .init(seed);
        const empty = try smp.alloc(i8, 32768);
        @memset(empty, 0);
        h.blank = try mc.EmptyChunk.initBlocks(smp, w, empty, 0, 0);
        for (&h.chunks, 0..) |*c, i| {
            c.* = try Chunk.initBlocks(smp, w, try makeTerrain(&terrain), @divFloor(@as(i32, @intCast(i)), 4) - 2, @mod(@as(i32, @intCast(i)), 4) - 2);
        }
        for (h.chunks) |c| c.generateSkylightMap();
        h.log.clearRetainingCapacity();
        return h;
    }

    fn destroy(h: *Harness) void {
        for (h.chunks) |c| c.deinit();
        h.blank.base.deinit();
        h.world.deinitLists();
        h.manager.base.deinit();
        h.info.deinit();
        for (h.probes.items) |e| gpa.destroy(e);
        h.probes.deinit(gpa);
        h.log.deinit(gpa);
        gpa.destroy(h);
    }

    fn state(h: *Harness, r: *const fixture.Record) !void {
        var all: std.ArrayList(u8) = .empty;
        defer all.deinit(gpa);
        for (h.chunks) |c| {
            try all.appendSlice(gpa, @ptrCast(c.blocks));
            try all.appendSlice(gpa, @ptrCast(c.data.data));
            try all.appendSlice(gpa, @ptrCast(c.skylight_map.data));
            try all.appendSlice(gpa, @ptrCast(c.blocklight_map.data));
            try all.appendSlice(gpa, @ptrCast(c.height_map));
        }
        try r.expectHashBytes(0, all.items);
        const w = &h.world;
        try r.expect(i32, 1, @intCast(w.lighting_to_update.items.len));
        try r.expect(i32, 2, @intCast(w.scheduled_tick_set.count()));
        try r.expect(i32, 3, @intCast(w.loaded_tile_entity_list.items.len));
        try r.expect(i32, 4, w.rand.nextInt());
        try r.expect(i64, 5, w.getWorldTime());
    }
};

fn makeTerrain(r: *java.Random) ![]i8 {
    const blocks = try smp.alloc(i8, 32768);
    for (0..256) |column| {
        const h: i32 = if (r.nextIntBound(6) == 0) 70 else 50 + r.nextIntBound(8);
        for (0..128) |yu| {
            const y: i32 = @intCast(yu);
            var id: i8 = 0;
            if (y < h - 4) {
                id = 1;
            } else if (y < h) {
                id = 3;
            } else if (y < 54) {
                id = 9;
            }
            if (y == h and r.nextIntBound(40) == 0) id = 89;
            if (y == h - 1 and r.nextIntBound(60) == 0) id = 11;
            blocks[column << 7 | yu] = id;
        }
    }
    return blocks;
}

fn moveByMotion(e: *Entity) void {
    e.pos_x += e.motion_x;
    e.pos_y += e.motion_y;
    e.pos_z += e.motion_z;
}

fn boxOf(r: *const fixture.Record) AxisAlignedBB {
    return .{ .min_x = r.arg(f64, 0), .min_y = r.arg(f64, 1), .min_z = r.arg(f64, 2), .max_x = r.arg(f64, 3), .max_y = r.arg(f64, 4), .max_z = r.arg(f64, 5) };
}

test "a world over real chunks behaves as b1.7.3's" {
    std.testing.refAllDecls(World);
    Material.clinit();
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

    var it = fixture.iter(@embedFile("fixtures/World.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("session")) {
            if (harness) |h| h.destroy();
            harness = null;
            harness = try Harness.create(r.arg(i64, 0), r.arg(i32, 1));
            continue;
        }
        const h = harness.?;
        const w = &h.world;
        errdefer std.debug.print("World.tsv line {d}: {s}\n", .{ r.line, r.method });
        AxisAlignedBB.clearBoundingBoxPool();
        if (r.is("state")) {
            try h.state(r);
        } else if (r.is("setBlockWithNotify")) {
            try r.expect(bool, 0, w.setBlockWithNotify(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3)));
            try h.expectLog(r, 1);
        } else if (r.is("setBlockAndMetadataWithNotify")) {
            try r.expect(bool, 0, w.setBlockAndMetadataWithNotify(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4)));
            try h.expectLog(r, 1);
        } else if (r.is("setBlockMetadataWithNotify")) {
            w.setBlockMetadataWithNotify(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3));
            try h.expectLog(r, 0);
        } else if (r.is("setBlock")) {
            try r.expect(bool, 0, w.setBlock(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3)));
            try h.expectLog(r, 1);
        } else if (r.is("query")) {
            const x = r.arg(i32, 0);
            const y = r.arg(i32, 1);
            const z = r.arg(i32, 2);
            const meta = r.arg(i32, 3);
            const m = w.getBlockMaterial(x, y, z);
            h.note(&.{ w.getBlockId(x, y, z), w.getBlockMetadata(x, y, z) });
            h.flag(w.isAirBlock(x, y, z));
            h.note(&.{
                if (m == Material.water) 1 else if (m == Material.rock) 2 else if (m == Material.air) 3 else 4,
                w.getBlockLightValue(x, y, z),
                w.getBlockLightValue_do(x, y, z, false),
                w.getFullBlockLightValue(x, y, z),
                w.getSavedLightValue(.sky, x, y, z),
                w.getSavedLightValue(.block, x, y, z),
            });
            h.flag(w.canBlockSeeTheSky(x, y, z));
            h.flag(w.canExistingBlockSeeTheSky(x, y, z));
            h.note(&.{ w.getHeightValue(x, z), w.getFirstUncoveredBlock(x, z), w.getTopSolidOrLiquidBlock(x, z) });
            h.flag(w.isBlockOpaqueCube(x, y, z));
            h.flag(w.isBlockNormalCube(x, y, z));
            h.flag(w.blockExists(x * 3, y, z));
            h.flag(w.doChunksNearChunkExist(x, y, z, meta));
            h.flag(w.isBlockGettingPowered(x, y, z));
            h.flag(w.isBlockIndirectlyGettingPowered(x, y, z));
            h.flag(w.canBlockBeRainedOn(x, y, z));
            h.flag(w.canBlockBePlacedAt(1 + @mod(meta, 4), x, y, z, meta > 7, 1));
            h.noteD(&.{ w.getLightBrightness(x, y, z), w.getBrightness(x, y, z, meta) });
            try h.expectLog(r, 0);
        } else if (r.is("box")) {
            var b = boxOf(r);
            var e: Entity = .{};
            h.flag(w.getIsAnyLiquid(&b));
            h.flag(w.isBoundingBoxBurning(&b));
            h.flag(w.isMaterialInBB(&b, Material.water));
            h.flag(w.isMaterialInBB(&b, Material.lava));
            h.flag(w.isAABBInMaterial(&b, Material.water));
            h.flag(w.handleMaterialAcceleration(&b, Material.water, &e));
            h.noteD(&.{ e.motion_x, e.motion_y, e.motion_z });
            const boxes = w.getCollidingBoundingBoxes(&e, &b);
            h.note(&.{@intCast(boxes.len)});
            for (boxes) |c| h.noteD(&.{ c.min_x, c.min_y, c.min_z, c.max_x, c.max_y, c.max_z });
            try h.expectLog(r, 0);
        } else if (r.is("rayTrace")) {
            const hit = w.func_28105_a(.createVectorHelper(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2)), .createVectorHelper(r.arg(f64, 3), r.arg(f64, 4), r.arg(f64, 5)), r.arg(bool, 6), r.arg(bool, 7));
            if (hit) |found| {
                h.note(&.{ found.block_x, found.block_y, found.block_z, found.side_hit });
                h.noteD(&.{ found.hit_vec.x_coord, found.hit_vec.y_coord, found.hit_vec.z_coord });
            }
            try r.expect(bool, 0, hit != null);
            try h.expectLog(r, 1);
        } else if (r.is("updatingLighting")) {
            try r.expect(bool, 0, w.updatingLighting());
            try h.expectLog(r, 1);
        } else if (r.is("TickUpdates")) {
            w.setWorldTime(w.getWorldTime() + r.arg(i32, 0));
            try r.expect(bool, 0, w.TickUpdates(r.arg(bool, 1)));
            try h.expectLog(r, 1);
        } else if (r.is("sky")) {
            const partial = r.arg(f32, 0);
            const meta = r.arg(i32, 1);
            if (r.arg(i32, 5) >= 0) {
                h.info.setRaining(r.arg(i32, 5) == 1);
                h.info.setThundering(r.arg(i32, 6) == 1);
                h.info.setRainTime(r.arg(i32, 7));
                h.info.setThunderTime(r.arg(i32, 8));
            }
            for (0..@intCast(meta * 8)) |_| try w.tick();
            w.field_27172_i = r.arg(i32, 2);
            var e: Entity = .{ .pos_x = @floatFromInt(r.arg(i32, 3)), .pos_z = @floatFromInt(r.arg(i32, 4)) };
            w.calculateInitialSkylight();
            h.note(&.{ w.calculateSkylightSubtracted(partial), w.skylight_subtracted });
            h.flag(w.isDaytime());
            h.flag(w.func_27160_B());
            h.flag(w.isRaining());
            h.noteD(&.{ w.getCelestialAngle(partial), w.func_27162_g(partial), w.func_27166_f(partial), w.getStarBrightness(partial) });
            var c = w.func_628_d(partial);
            h.noteD(&.{ c.x_coord, c.y_coord, c.z_coord });
            c = w.func_4079_a(&e, partial);
            h.noteD(&.{ c.x_coord, c.y_coord, c.z_coord });
            try h.expectLog(r, 0);
        } else if (r.is("join")) {
            const e = try gpa.create(Entity);
            e.* = .{ .entity_id = r.arg(i32, 0), .motion_x = r.arg(f64, 4), .motion_z = r.arg(f64, 5), .prevent_entity_spawning = r.arg(bool, 6), .update_hook = moveByMotion };
            try h.probes.append(gpa, e);
            e.setPosition(r.arg(f64, 1), r.arg(f64, 2), r.arg(f64, 3));
            try r.expect(bool, 0, w.entityJoinedWorld(e));
            try h.expectLog(r, 1);
        } else if (r.is("setEntityDead")) {
            w.setEntityDead(h.probes.items[@intCast(r.arg(i32, 0))]);
            try h.expectLog(r, 0);
        } else if (r.is("ride")) {
            const rider = h.probes.items[@intCast(r.arg(i32, 0))];
            const mount = h.probes.items[@intCast(r.arg(i32, 1))];
            rider.riding_entity = mount;
            mount.ridden_by_entity = rider;
        } else if (r.is("unload")) {
            w.func_632_b(&.{h.probes.items[@intCast(r.arg(i32, 0))]});
        } else if (r.is("joinEntityInSurroundings")) {
            w.joinEntityInSurroundings(h.probes.items[@intCast(r.arg(i32, 0))]);
        } else if (r.is("nudge")) {
            const e = h.probes.items[@intCast(r.arg(i32, 0))];
            const meta = r.arg(i32, 1);
            e.pos_y = if (meta == 15) std.math.nan(f64) else e.pos_y + 17;
            e.rotation_yaw = if (meta == 14) std.math.inf(f32) else 3.0;
        } else if (r.is("updateEntities")) {
            if (r.arg(bool, 0)) w.updateEntities() else w.updateEntityList();
            h.ids(w.getLoadedEntityList());
            for (w.getLoadedEntityList()) |e| {
                h.note(&.{ e.chunk_coord_x, e.chunk_coord_y, e.chunk_coord_z, @intFromBool(e.added_to_chunk), @intFromBool(e.riding_entity != null) });
                h.noteD(&.{ e.pos_x, e.pos_y, e.pos_z, e.last_tick_pos_x, e.rotation_yaw });
            }
            try h.expectLog(r, 0);
        } else if (r.is("entities")) {
            var b = boxOf(r);
            h.ids(w.getEntitiesWithinAABBExcludingEntity(null, &b));
            const all = w.getEntitiesWithinAABB(Entity, &b);
            defer gpa.free(all);
            h.ids(all);
            h.flag(w.checkIfAABBIsClear(&b));
            h.flag(w.countEntities(.imob) >= 0);
            try h.expectLog(r, 0);
        } else if (r.is("caveSounds")) {
            var near: [2]EntityPlayer = @splat(.{});
            for (&near) |*p| {
                p.base.base.pos_x = @as(f64, @floatFromInt(r.arg(i32, 0))) + 0.5;
                p.base.base.pos_y = @floatFromInt(r.arg(i32, 1));
                p.base.base.pos_z = @as(f64, @floatFromInt(r.arg(i32, 2))) + 0.5;
                try w.player_entities.append(gpa, p);
            }
            for (0..4) |_| w.updateBlocksAndPlayCaveSounds();
            w.player_entities.clearRetainingCapacity();
            try h.expectLog(r, 0);
        } else if (r.is("onBlockHit")) {
            const x = r.arg(i32, 0);
            const y = r.arg(i32, 1);
            const z = r.arg(i32, 2);
            const face = r.arg(i32, 3);
            if (r.arg(bool, 4)) _ = w.setBlockWithNotify(x, y, z, 51);
            var d = [3]i32{ 0, 0, 0 };
            if (face == 0) d[1] = 1;
            if (face == 1) d[1] = -1;
            if (face == 2) d[2] = 1;
            if (face == 3) d[2] = -1;
            if (face == 4) d[0] = 1;
            if (face == 5) d[0] = -1;
            w.onBlockHit(null, x + d[0], y + d[1], z + d[2], face);
            try h.expectLog(r, 0);
        } else if (r.is("setChunkData")) {
            const sx = r.arg(i32, 3);
            const sy = r.arg(i32, 4);
            const sz = r.arg(i32, 5);
            const data = try gpa.alloc(i8, @intCast(@divTrunc(sx * sy * sz * 5, 2)));
            defer gpa.free(data);
            for (data, 0..) |*v, i| v.* = if (i % 7 == 0) 3 else if (i % 5 == 0) 0 else 1;
            w.setChunkData(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), sx, sy, sz, data);
            try h.expectLog(r, 0);
        } else if (r.is("setSpawnLocation")) {
            w.setSpawnLocation();
            const p = w.getSpawnPoint();
            try r.expect(i32, 0, p.x);
            try r.expect(i32, 1, p.y);
            try r.expect(i32, 2, p.z);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
