const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const Chunk = mc.Chunk;
const Entity = mc.Entity;
const EntityPlayer = mc.EntityPlayer;
const TileEntity = mc.TileEntity;
const World = mc.World;
const Record = fixture.Record;

const gpa = std.testing.allocator;
// The world's own: tile entities, lightning and chunks are nobody's to free.
const smp = std.heap.smp_allocator;

fn celestialAngle(time: i64, partial: f32) f32 {
    return @as(f32, @floatFromInt(java.int.lrem(time, 24000))) / 24000.0 + partial * 0.001;
}

fn kindOf(x: usize, z: usize) usize {
    return (x * 7 + z * 3) & 7;
}

fn blockOf(terrain: i32, column: usize, y: usize) i8 {
    switch (terrain) {
        0 => return if (y < 57) 1 else if (y < 60) 3 else 0,
        1 => return if (y < 60 and (y < 10 or y > 13)) 1 else 0,
        2 => {
            if (y < 59) return if (column == 7) 0 else 1;
            if (column == 0) return 1;
            if (y > 59) return 0;
            return ([_]i8{ 1, 9, 1, 79, 89, 9, 3, 0 })[column];
        },
        else => return 0,
    }
}

fn move(e: *Entity) void {
    e.pos_x += e.motion_x;
    e.pos_y += e.motion_y;
    e.pos_z += e.motion_z;
    // Two fields that a probe does not use hold how much it turns.
    e.rotation_yaw += e.step_height;
    e.rotation_pitch += e.entity_collision_reduction;
}

const Harness = struct {
    world: World,
    provider: mc.WorldProvider = .{ .celestial_angle = celestialAngle },
    manager: mc.WorldChunkManagerHell,
    info: mc.WorldInfo,
    storage: mc.MapStorage,
    chunks: [64]*Chunk = undefined,
    blank: *mc.EmptyChunk = undefined,
    mode: i32 = 0,
    unloads: i32 = 0,
    saves: bool = false,
    log: std.ArrayList(u8) = .empty,
    probes: std.ArrayList(*Entity) = .empty,
    tiles: std.ArrayList(*TileEntity) = .empty,
    players: std.ArrayList(*EntityPlayer) = .empty,

    // The chunk provider.

    fn inside(x: i32, z: i32) bool {
        return x >= -4 and x < 4 and z >= -4 and z < 4;
    }
    pub fn chunkExists(h: *Harness, x: i32, z: i32) bool {
        return h.mode != 2 and (h.mode != 0 or inside(x, z));
    }
    pub fn provideChunk(h: *Harness, _: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
        return if (inside(x, z) or h.mode == 1) h.chunks[@intCast(((x + 4) & 7) * 8 + ((z + 4) & 7))] else &h.blank.base;
    }
    pub fn prepareChunk(h: *Harness, a: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
        return h.provideChunk(a, x, z);
    }
    pub fn populate(_: *Harness, _: mc.IChunkProvider, _: i32, _: i32) anyerror!void {}
    pub fn saveChunks(h: *Harness, all: bool, progress: ?mc.IProgressUpdate) anyerror!bool {
        if (h.saves) h.note(&.{ 21, @intFromBool(all), @intFromBool(progress != null) });
        return true;
    }
    pub fn unload100OldestChunks(h: *Harness) anyerror!bool {
        h.note(&.{ 20, h.unloads });
        defer h.unloads -= 1;
        return h.unloads > 0;
    }
    pub fn canSave(h: *Harness) bool {
        return h.saves;
    }
    pub fn makeString(_: *Harness) []const u8 {
        return "fake";
    }

    // The save handler and the progress screen.

    pub fn loadWorldInfo(_: *Harness) anyerror!?mc.WorldInfo {
        return null;
    }
    pub fn checkSessionLock(h: *Harness) anyerror!void {
        h.note(&.{22});
    }
    pub fn getChunkLoader(_: *Harness, _: *mc.WorldProvider) anyerror!?mc.IChunkLoader {
        return null;
    }
    pub fn saveWorldInfoAndPlayer(h: *Harness, info: *mc.WorldInfo, players: []const *EntityPlayer) anyerror!void {
        h.note(&.{ 23, @intFromBool(info == &h.info), @intCast(players.len) });
    }
    pub fn saveWorldInfo(_: *Harness, _: *mc.WorldInfo) anyerror!void {}
    pub fn getMapFileFromName(_: *Harness, _: std.mem.Allocator, _: []const u8) anyerror!?[]u8 {
        return null;
    }
    pub fn resetProgressAndMessage(h: *Harness, message: []const u8) void {
        h.note(&.{ 24, java.string.hashCode(message) });
    }
    pub fn displayLoadingString(h: *Harness, message: []const u8) void {
        h.note(&.{ 25, java.string.hashCode(message) });
    }
    pub fn setLoadingProgress(h: *Harness, percent: i32) void {
        h.note(&.{ 26, percent });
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
        h.noteD(&.{ x, y, z, a, b, c });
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
    pub fn doNothingWithTileEntity(h: *Harness, x: i32, y: i32, z: i32, _: *TileEntity) void {
        h.note(&.{ 9, x, y, z });
    }
    pub fn playAuxSFX(h: *Harness, _: ?*EntityPlayer, a: i32, x: i32, y: i32, z: i32, d: i32) void {
        h.note(&.{ 10, a, x, y, z, d });
    }

    fn expectLog(h: *Harness, r: *const Record, i: usize) !void {
        try r.expectHashBytes(i, h.log.items);
        h.log.clearRetainingCapacity();
    }

    fn create(seed: i64, terrain: i32, snow: bool) !*Harness {
        const h = try gpa.create(Harness);
        h.* = .{
            .world = .{ .gpa = smp, .rand = .init(seed) },
            .manager = .init(gpa, if (snow) mc.BiomeGenBase.taiga else mc.BiomeGenBase.forest, if (snow) 0.1 else 0.7, 0.5),
            .info = try .initSeed(gpa, seed, "w"),
            .storage = .init(gpa, std.testing.io, null),
        };
        for (&h.provider.light_brightness_table, 0..) |*v, i| v.* = @as(f32, @floatFromInt(i)) / 16.0;
        h.provider.world_chunk_mgr = &h.manager.base;
        const w = &h.world;
        w.world_info = &h.info;
        w.map_storage = &h.storage;
        w.provider = &h.provider;
        w.field_9437_g = @as(i32, @truncate(seed)) *% 31;
        w.sound_counter = 3;
        w.spawn_hostile_mobs = false;
        w.spawn_peaceful_mobs = false;
        w.chunk_provider = .from(Harness, h);
        w.save_handler = .from(Harness, h);
        w.addWorldAccess(.from(Harness, h));

        const empty = try smp.alloc(i8, 32768);
        @memset(empty, 0);
        h.blank = try mc.EmptyChunk.initBlocks(smp, w, empty, 0, 0);
        for (&h.chunks, 0..) |*slot, i| {
            const blocks = try smp.alloc(i8, 32768);
            for (0..256) |c| {
                for (0..128) |y| blocks[c << 7 | y] = blockOf(terrain, kindOf(c >> 4, c & 15), y);
            }
            const chunk = try Chunk.initBlocks(smp, w, blocks, @as(i32, @intCast(i / 8)) - 4, @as(i32, @intCast(i % 8)) - 4);
            slot.* = chunk;
            if (terrain != 2) continue;
            for (0..256) |c| {
                const x: i32 = @intCast(c >> 4);
                const z: i32 = @intCast(c & 15);
                if (kindOf(c >> 4, c & 15) == 4) chunk.blocklight_map.setNibble(x, 60, z, 9 + (z & 1));
                if (kindOf(c >> 4, c & 15) == 5) chunk.data.setNibble(x, 59, z, 3);
            }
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
        h.storage.deinit();
        for (h.probes.items) |e| gpa.destroy(e);
        h.probes.deinit(gpa);
        for (h.players.items) |p| gpa.destroy(p);
        h.players.deinit(gpa);
        for (h.tiles.items) |t| t.destroy(gpa);
        h.tiles.deinit(gpa);
        h.log.deinit(gpa);
        gpa.destroy(h);
    }

    fn state(h: *Harness, r: *const Record) !void {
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
        try r.expect(i32, 1, h.pendingLight());
        try r.expect(i32, 2, @intCast(w.scheduled_tick_set.count()));
        try r.expect(i32, 3, @intCast(w.loaded_tile_entity_list.items.len));
        try r.expect(i32, 4, w.rand.nextInt());
        try r.expect(i64, 5, w.getWorldTime());
    }

    fn pendingLight(h: *Harness) i32 {
        return @intCast(h.world.lighting_to_update.items.len);
    }

    fn edge(h: *Harness, x: i32, y: i32, z: i32) void {
        const w = &h.world;
        h.flag(w.setBlockAndMetadata(x, y, z, 20, 2));
        h.note(&.{ w.getBlockId(x, y, z), w.getBlockMetadata(x, y, z) });
        h.flag(w.setBlockMetadata(x, y, z, 5));
        h.note(&.{w.getBlockMetadata(x, y, z)});
        w.setBlockMetadataWithNotify(x, y, z, 6);
        h.note(&.{w.getBlockMetadata(x, y, z)});
        h.flag(w.setBlock(x, y, z, 1));
        h.note(&.{ w.getBlockId(x, y, z), w.getBlockLightValue(x, y, z), w.getBlockLightValue_do(x, y, z, false) });
        h.flag(w.canExistingBlockSeeTheSky(x, y, z));
        h.note(&.{w.getHeightValue(x, z)});
        for (mc.EnumSkyBlock.values()) |kind| {
            h.note(&.{w.getSavedLightValue(kind, x, y, z)});
            w.setLightValue(kind, x, y, z, 7);
            h.note(&.{w.getSavedLightValue(kind, x, y, z)});
            w.neighborLightPropagationChanged(kind, x, y, z, 3);
            h.note(&.{h.pendingLight()});
        }
    }

    fn light(h: *Harness, r: *const Record) void {
        const w = &h.world;
        const kind: mc.EnumSkyBlock = if (r.arg(bool, 0)) .block else .sky;
        World.lighting_updates_scheduled = r.arg(i32, 8);
        h.provider.has_no_sky = r.arg(bool, 9);
        w.scheduleLightingUpdate_do(kind, r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5), r.arg(i32, 6), r.arg(bool, 7));
        w.neighborLightPropagationChanged(kind, r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), 2);
        h.note(&.{World.lighting_updates_scheduled});
        h.provider.has_no_sky = false;
        World.lighting_updates_scheduled = 0;
        h.note(&.{h.pendingLight()});
        for (w.lighting_to_update.items) |b| {
            h.note(&.{ @intFromBool(b.sky_block == .block), b.min_x, b.min_y, b.min_z, b.max_x, b.max_y, b.max_z });
        }
    }

    fn idOf(e: ?*Entity) i32 {
        return if (e) |other| other.entity_id else 0;
    }

    fn entities(h: *Harness) void {
        h.note(&.{@intCast(h.world.loaded_entity_list.items.len)});
        for (h.world.loaded_entity_list.items) |e| h.note(&.{e.entity_id});
        for (h.probes.items) |e| {
            h.flag(e.added_to_chunk);
            h.flag(e.is_dead);
            h.note(&.{ e.chunk_coord_x, e.chunk_coord_y, e.chunk_coord_z, idOf(e.riding_entity), idOf(e.ridden_by_entity) });
            h.noteD(&.{ e.pos_x, e.pos_y, e.pos_z, e.last_tick_pos_x, e.last_tick_pos_y, e.last_tick_pos_z, e.rotation_yaw, e.rotation_pitch, e.prev_rotation_yaw, e.prev_rotation_pitch });
        }
        for (h.chunks) |c| {
            for (c.entities) |list| {
                for (list.items) |e| h.note(&.{ c.x_position, c.z_position, e.entity_id });
            }
        }
    }

    fn probe(h: *Harness, i: i32) ?*Entity {
        return if (i < 0) null else h.probes.items[@intCast(i)];
    }

    fn indexIn(list: []const *TileEntity, tile: *TileEntity) i32 {
        return if (std.mem.findScalar(*TileEntity, list, tile)) |i| @intCast(i) else -1;
    }

    fn tileState(h: *Harness) void {
        const loaded = h.world.loaded_tile_entity_list.items;
        const pending = h.world.field_30900_e.items;
        h.note(&.{ @intCast(loaded.len), @intCast(pending.len) });
        for (h.tiles.items) |t| {
            h.note(&.{ t.x_coord, t.y_coord, t.z_coord, indexIn(loaded, t), indexIn(pending, t) });
            h.flag(t.func_31006_g());
        }
    }

    fn schedule(h: *Harness, r: *const Record) void {
        const w = &h.world;
        const x = r.arg(i32, 0);
        const y = r.arg(i32, 1);
        const z = r.arg(i32, 2);
        w.scheduled_updates_are_immediate = r.arg(bool, 5);
        w.scheduleBlockUpdate(x, y, z, r.arg(i32, 3), r.arg(i32, 4));
        w.scheduled_updates_are_immediate = false;
        const tree = w.scheduled_tick_tree_set.items;
        h.note(&.{@intCast(tree.len)});
        var i = tree.len;
        while (i > 0) {
            i -= 1;
            const e = tree[i];
            h.note(&.{ e.x_coord, e.y_coord, e.z_coord, e.block_id, @truncate(e.scheduled_time) });
        }
        h.note(&.{w.getBlockId(x, y, z)});
    }

    fn addPlayer(h: *Harness, id: i32) !*EntityPlayer {
        const p = try gpa.create(EntityPlayer);
        p.* = .{};
        p.base.base.entity_id = id;
        p.base.base.world_obj = &h.world;
        try h.players.append(gpa, p);
        return p;
    }

    fn playerState(h: *Harness) void {
        for (h.players.items) |p| {
            h.flag(p.isPlayerSleeping());
            h.note(&.{p.sleep_timer});
        }
        h.flag(h.world.all_players_sleeping);
        h.flag(h.info.getRaining());
        h.flag(h.info.getThundering());
        h.note(&.{ h.info.getRainTime(), h.info.getThunderTime() });
    }

    fn setRain(h: *Harness, strength: f32) void {
        h.world.raining_strength = strength;
        h.world.prev_raining_strength = strength;
    }

    fn randomTicks(h: *Harness, r: *const Record) !void {
        const w = &h.world;
        h.setRain(r.arg(f32, 2));
        w.thundering_strength = r.arg(f32, 3);
        w.prev_thundering_strength = r.arg(f32, 3);
        for (0..@intCast(r.arg(i32, 0))) |_| {
            w.sound_counter = r.arg(i32, 1);
            w.updateBlocksAndPlayCaveSounds();
            h.note(&.{w.sound_counter});
        }
        h.note(&.{ @intCast(w.weather_effects.items.len), w.field_27168_f, w.field_9437_g });
        for (w.weather_effects.items) |e| h.noteD(&.{ e.pos_x, e.pos_y, e.pos_z });
        try r.expect(i32, 0, w.rand.nextInt());
    }

    fn spawnPlayer(h: *Harness, r: *const Record) !void {
        const w = &h.world;
        var slots: [1024]?*Chunk = @splat(null);
        var provider: mc.ChunkProviderLoadOrGenerate = .init(gpa);
        defer provider.deinit();
        provider.chunks = &slots;
        provider.blank_chunk = &h.blank.base;
        provider.world_obj = w;
        const before = w.chunk_provider;
        defer w.chunk_provider = before;
        w.chunk_provider = provider.iface();
        const p = try h.addPlayer(200);
        p.base.base.pos_x = r.arg(f64, 0);
        p.base.base.pos_z = -r.arg(f64, 0);
        w.spawnPlayerWithLoadedChunks(p);
        try r.expect(i32, 0, provider.cur_chunk_x);
        try r.expect(i32, 1, provider.cur_chunk_y);
        try r.expect(i32, 2, @intCast(w.player_entities.items.len));
        try r.expect(i32, 3, @intCast(w.loaded_entity_list.items.len));
    }

    fn play(h: *Harness, r: *const Record) !void {
        const w = &h.world;
        if (r.is("state")) {
            try h.state(r);
        } else if (r.is("mode")) {
            h.mode = r.arg(i32, 0);
        } else if (r.is("edge")) {
            h.edge(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
            try h.expectLog(r, 0);
        } else if (r.is("clearLight")) {
            w.lighting_to_update.clearRetainingCapacity();
        } else if (r.is("light")) {
            h.light(r);
            try h.expectLog(r, 0);
        } else if (r.is("updatingLighting")) {
            w.lighting_updates_counter = r.arg(i32, 0);
            try r.expect(bool, 0, w.updatingLighting());
            try r.expect(i32, 1, w.lighting_updates_counter);
            w.lighting_updates_counter = 0;
            try r.expect(i32, 2, h.pendingLight());
            try h.expectLog(r, 3);
        } else if (r.is("flood")) {
            w.lighting_to_update.clearRetainingCapacity();
            try w.lighting_to_update.appendNTimes(smp, .init(.sky, 1, 1, 1, 1, 1, 1), @intCast(r.arg(i32, 0)));
            w.scheduleLightingUpdate_do(.block, 3, 60, 3, 4, 61, 4, false);
            try r.expect(i32, 0, h.pendingLight());
            w.lighting_to_update.clearRetainingCapacity();
        } else if (r.is("ray")) {
            const hit = w.func_28105_a(.createVectorHelper(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2)), .createVectorHelper(r.arg(f64, 3), r.arg(f64, 4), r.arg(f64, 5)), false, false);
            if (hit) |found| {
                h.note(&.{ found.block_x, found.block_y, found.block_z, found.side_hit });
                h.noteD(&.{ found.hit_vec.x_coord, found.hit_vec.y_coord, found.hit_vec.z_coord });
            }
            try r.expect(bool, 0, hit != null);
            try h.expectLog(r, 1);
        } else if (r.is("probe")) {
            const e = try gpa.create(Entity);
            e.* = .{ .entity_id = @intCast(h.probes.items.len + 1), .world_obj = w, .update_hook = move };
            try h.probes.append(gpa, e);
            e.setPosition(r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2));
            e.motion_x = r.arg(f64, 3);
            e.motion_y = r.arg(f64, 4);
            e.motion_z = r.arg(f64, 5);
            e.rotation_yaw = r.arg(f32, 6);
            e.rotation_pitch = r.arg(f32, 7);
            e.step_height = r.arg(f32, 8);
            e.entity_collision_reduction = r.arg(f32, 9);
            try r.expect(bool, 0, w.entityJoinedWorld(e));
            try h.expectLog(r, 1);
        } else if (r.is("link")) {
            const e = h.probe(r.arg(i32, 0)).?;
            e.riding_entity = h.probe(r.arg(i32, 1));
            e.ridden_by_entity = h.probe(r.arg(i32, 2));
        } else if (r.is("flags")) {
            const e = h.probe(r.arg(i32, 0)).?;
            e.is_dead = r.arg(bool, 1);
            e.added_to_chunk = r.arg(bool, 2);
        } else if (r.is("unload")) {
            w.func_632_b(&.{h.probe(r.arg(i32, 0)).?});
        } else if (r.is("updateEntities")) {
            w.updateEntities();
            h.entities();
            try h.expectLog(r, 0);
        } else if (r.is("updateEntityList")) {
            w.updateEntityList();
            h.entities();
            try h.expectLog(r, 0);
        } else if (r.is("force")) {
            w.updateEntityWithOptionalForce(h.probe(r.arg(i32, 0)).?, r.arg(bool, 1));
            h.entities();
            try h.expectLog(r, 0);
        } else if (r.is("removeProbe")) {
            w.removePlayer(h.probe(r.arg(i32, 0)).?);
            h.entities();
            try h.expectLog(r, 0);
        } else if (r.is("loaded")) {
            for (h.chunks) |c| c.is_chunk_loaded = true;
        } else if (r.is("put")) {
            try r.expect(bool, 0, w.setBlock(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3)));
            try h.expectLog(r, 1);
        } else if (r.is("tile")) {
            const t = &(try mc.TileEntitySign.init(gpa)).base;
            try h.tiles.append(gpa, t);
            t.x_coord = r.arg(i32, 0);
            t.y_coord = r.arg(i32, 1);
            t.z_coord = r.arg(i32, 2);
            if (r.arg(bool, 3)) t.func_31005_i();
        } else if (r.is("ticking")) {
            w.field_31055_l = r.arg(bool, 0);
        } else if (r.is("setTile")) {
            const t = h.tiles.items[@intCast(r.arg(i32, 0))];
            w.setBlockTileEntity(r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), t);
            h.flag(w.getBlockTileEntity(r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3)) == t);
            h.tileState();
            try h.expectLog(r, 0);
        } else if (r.is("removeTile")) {
            w.removeBlockTileEntity(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
            h.tileState();
            try h.expectLog(r, 0);
        } else if (r.is("addTiles")) {
            w.func_31054_a(h.tiles.items[@intCast(r.arg(i32, 0))..@intCast(r.arg(i32, 1))]);
            h.tileState();
            try h.expectLog(r, 0);
        } else if (r.is("updateTiles")) {
            w.updateEntities();
            h.tileState();
            try h.expectLog(r, 0);
        } else if (r.is("changedTile")) {
            for (h.chunks) |c| c.is_modified = false;
            w.func_698_b(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), h.tiles.items[0]);
            var changed: i32 = 0;
            for (h.chunks) |c| changed += @intFromBool(c.is_modified);
            try r.expect(i32, 0, changed);
            try h.expectLog(r, 1);
        } else if (r.is("time")) {
            w.setWorldTime(r.arg(i64, 0));
        } else if (r.is("schedule")) {
            h.schedule(r);
            try h.expectLog(r, 0);
        } else if (r.is("TickUpdates")) {
            try r.expect(bool, 0, w.TickUpdates(r.arg(bool, 0)));
            for (0..6) |x| h.note(&.{w.getBlockId(@intCast(x), 59, 0)});
            try h.expectLog(r, 1);
        } else if (r.is("player")) {
            const p = try h.addPlayer(@intCast(100 + h.players.items.len));
            p.base.base.pos_x = r.arg(f64, 0);
            p.base.base.pos_y = r.arg(f64, 1);
            p.base.base.pos_z = r.arg(f64, 2);
            p.sleeping = r.arg(bool, 3);
            p.sleep_timer = r.arg(i32, 4);
            try w.player_entities.append(smp, p);
        } else if (r.is("sleepingFlag")) {
            w.updateAllPlayersSleepingFlag();
            h.info.setRaining(true);
            h.info.setRainTime(70);
            h.info.setThunderTime(1);
            h.playerState();
            try h.expectLog(r, 0);
        } else if (r.is("asleep")) {
            // One field with a name for each side.
            w.multiplayer_world = r.arg(bool, 0);
            w.singleplayer_world = r.arg(bool, 0);
            try r.expect(bool, 0, w.isAllPlayersFullyAsleep());
            w.multiplayer_world = false;
            w.singleplayer_world = false;
        } else if (r.is("tick")) {
            w.setWorldTime(r.arg(i64, 2));
            w.setAllowedMobSpawns(r.arg(bool, 0), false);
            w.difficulty_setting = r.arg(i32, 1);
            try w.tick();
            h.playerState();
            try r.expect(i64, 0, w.getWorldTime());
            try r.expect(i32, 1, w.skylight_subtracted);
            try h.expectLog(r, 2);
        } else if (r.is("wake")) {
            w.wakeUpAllPlayers();
            h.playerState();
            try h.expectLog(r, 0);
        } else if (r.is("removePlayer")) {
            // Leaving closes the inventory, and there is nothing in it.
            var empty: mc.Container = .init(gpa);
            defer empty.deinit();
            const p = h.players.items[@intCast(r.arg(i32, 0))];
            p.inventory_slots = &empty;
            w.removePlayer(&p.base.base);
            p.inventory_slots = null;
            h.playerState();
            try r.expect(i32, 0, @intCast(w.player_entities.items.len));
            try r.expect(i32, 1, @intCast(w.loaded_entity_list.items.len));
            try h.expectLog(r, 2);
        } else if (r.is("randomTicks")) {
            try h.randomTicks(r);
            try h.expectLog(r, 1);
        } else if (r.is("shade")) {
            const both: i8 = @intCast(r.arg(i32, 0) * 0x11);
            for (h.chunks) |c| @memset(c.skylight_map.data, both);
        } else if (r.is("seed")) {
            w.rand.setSeed(r.arg(i64, 0));
        } else if (r.is("rainedOn")) {
            h.setRain(r.arg(f32, 0));
            try r.expect(bool, 0, w.canBlockBeRainedOn(r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3)));
        } else if (r.is("setChunkData")) {
            const sx = r.arg(i32, 3);
            const sy = r.arg(i32, 4);
            const sz = r.arg(i32, 5);
            const data = try gpa.alloc(i8, @intCast(@divTrunc(sx * sy * sz * 5, 2)));
            defer gpa.free(data);
            for (data, 0..) |*v, i| v.* = if (i % 7 == 0) 3 else if (i % 5 == 0) 0 else 1;
            w.setChunkData(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), sx, sy, sz, data);
            try h.expectLog(r, 0);
        } else if (r.is("getChunkData")) {
            const data = try w.getChunkData(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5));
            defer gpa.free(data);
            try r.expect(i32, 0, @intCast(data.len));
            try r.expectHashBytes(1, @ptrCast(data));
        } else if (r.is("playNoteAt")) {
            w.playNoteAt(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), 2, 11);
            try h.expectLog(r, 0);
        } else if (r.is("unloadAll")) {
            h.unloads = r.arg(i32, 0);
            try w.func_656_j();
            try r.expect(i32, 0, h.unloads);
            try h.expectLog(r, 1);
        } else if (r.is("quit")) {
            w.sendQuittingDisconnectingPacket();
            try h.expectLog(r, 0);
        } else if (r.is("spawnPlayer")) {
            try h.spawnPlayer(r);
            try h.expectLog(r, 4);
        } else if (r.is("saveWorld")) {
            h.saves = r.arg(bool, 2);
            try w.saveWorld(r.arg(bool, 0), if (r.arg(bool, 1)) .from(Harness, h) else null);
            h.saves = false;
            try h.expectLog(r, 0);
        } else if (r.is("top")) {
            try r.expect(i32, 0, w.findTopSolidBlock(r.arg(i32, 0), r.arg(i32, 1)));
            try r.expect(i32, 1, w.getTopSolidOrLiquidBlock(r.arg(i32, 0), r.arg(i32, 1)));
        } else if (r.is("anyBlock")) {
            const box: mc.AxisAlignedBB = .{ .min_x = r.arg(f64, 0), .min_y = r.arg(f64, 1), .min_z = r.arg(f64, 2), .max_x = r.arg(f64, 3), .max_y = r.arg(f64, 4), .max_z = r.arg(f64, 5) };
            try r.expect(bool, 0, w.func_27069_b(&box));
            try r.expect(bool, 1, w.getIsAnyLiquid(&box));
        } else if (r.is("pistonElsewhere")) {
            _ = w.setBlockAndMetadata(3, 60, 3, r.arg(i32, 0), r.arg(i32, 1));
            h.log.clearRetainingCapacity();
            const piston = mc.Block.blocksList[if (r.arg(bool, 2)) mc.Blocks.id.pistonStickyBase else mc.Blocks.id.pistonBase].?;
            java.oop.virtual(mc.Block, "onNeighborBlockChange", piston, .{ w, 3, 60, 3, 0 });
            try r.expect(i32, 0, w.getBlockId(3, 60, 3));
            try r.expect(i32, 1, w.getBlockMetadata(3, 60, 3));
            try h.expectLog(r, 2);
            for ([_][3]i32{ .{ 3, 60, 3 }, .{ 2, 60, 3 }, .{ 4, 60, 3 }, .{ 3, 60, 2 }, .{ 3, 60, 4 }, .{ 3, 61, 3 } }) |at| _ = w.setBlock(at[0], at[1], at[2], 0);
            _ = w.setBlock(3, 59, 3, 3);
        } else if (r.is("movingEntity")) {
            const moving = java.oop.cast(mc.BlockPistonMoving, mc.Block.blocksList[mc.Blocks.id.pistonMoving].?);
            try r.expect(bool, 0, moving.getBlockEntity() == null);
        } else return error.UncheckedFixtureMethod;
    }
};

// The records of the client's or the server's World, over the port built for the same side.
pub fn check(records: []const u8) !void {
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

    var harness: ?*Harness = null;
    defer if (harness) |h| h.destroy();

    var it = fixture.iter(records);
    while (it.next()) |rec| {
        errdefer std.debug.print("WorldEdges, line {d}: {s}\n", .{ rec.line, rec.method });
        mc.AxisAlignedBB.clearBoundingBoxPool();
        if (rec.is("world")) {
            if (harness) |h| h.destroy();
            harness = null;
            harness = try Harness.create(rec.arg(i64, 0), rec.arg(i32, 1), rec.arg(bool, 2));
        } else try harness.?.play(&rec);
    }
}

test "a world at its edges behaves as b1.7.3's" {
    if (mc.side != .client) return error.SkipZigTest;
    try check(@embedFile("fixtures/WorldEdges.tsv"));
}
