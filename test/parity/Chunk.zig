const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const Block = mc.Block;
const Chunk = mc.Chunk;
const Entity = mc.Entity;
const TileEntity = mc.TileEntity;
const World = mc.World;

const gpa = std.testing.allocator;

const Harness = struct {
    world: World = .{ .rand = .init(0) },
    provider: mc.WorldProvider = .{},
    chunk: ?*Chunk = null,
    log: std.ArrayList(u8) = .empty,
    time: i64 = 0,
    // Every tile entity made, freed with the chunk.
    tiles: std.ArrayList(*TileEntity) = .empty,
    block_tiles: std.ArrayList(*TileEntity) = .empty,
    entities: std.ArrayList(*Entity) = .empty,
    vtable: World.Hooks.VTable = undefined,
    chunk_vtable: World.ChunkHooks.VTable = undefined,

    fn attach(h: *Harness) void {
        h.vtable.getHeightValue = getHeightValue;
        h.vtable.getWorldTime = getWorldTime;
        h.chunk_vtable.scheduleLightingUpdate = scheduleLightingUpdate;
        h.chunk_vtable.markBlocksDirtyVertical = markBlocksDirtyVertical;
        h.chunk_vtable.setBlockTileEntity = setBlockTileEntity;
        h.chunk_vtable.removeBlockTileEntity = removeBlockTileEntity;
        h.chunk_vtable.addLoadedTileEntity = addLoadedTileEntity;
        h.chunk_vtable.func_31054_a = loadTiles;
        h.chunk_vtable.func_636_a = loadEntities;
        h.chunk_vtable.func_632_b = unloadEntities;
        h.world.hooks = .{ .ptr = h, .vtable = &h.vtable };
        h.world.chunk_hooks = .{ .ptr = h, .vtable = &h.chunk_vtable };
        h.world.provider = &h.provider;
    }

    fn clear(h: *Harness) void {
        if (h.chunk) |c| c.deinit();
        h.chunk = null;
        for (h.tiles.items) |t| t.destroy(gpa);
        h.tiles.clearRetainingCapacity();
        // BlockMobSpawner allocates from the smp allocator.
        for (h.block_tiles.items) |t| t.destroy(std.heap.smp_allocator);
        h.block_tiles.clearRetainingCapacity();
        for (h.entities.items) |e| gpa.destroy(e);
        h.entities.clearRetainingCapacity();
    }

    fn deinit(h: *Harness) void {
        h.clear();
        h.tiles.deinit(gpa);
        h.block_tiles.deinit(gpa);
        h.entities.deinit(gpa);
        h.log.deinit(gpa);
    }

    fn note(h: *Harness, values: []const i32) void {
        for (values) |v| {
            var b: [4]u8 = undefined;
            std.mem.writeInt(i32, &b, v, .big);
            h.log.appendSlice(gpa, &b) catch @panic("OOM");
        }
    }

    fn noteTile(h: *Harness, t: *const TileEntity) void {
        h.note(&.{ t.x_coord, t.y_coord, t.z_coord, @intFromBool(t.func_31006_g()) });
    }

    fn expectLog(h: *Harness, r: *const fixture.Record, i: usize) !void {
        try r.expectHashBytes(i, h.log.items);
        h.log.clearRetainingCapacity();
    }

    fn newSpawner(h: *Harness) !*TileEntity {
        const t = &(try mc.TileEntityMobSpawner.init(gpa)).base;
        try h.tiles.append(gpa, t);
        return t;
    }

    fn from(p: *anyopaque) *Harness {
        return @ptrCast(@alignCast(p));
    }

    fn getHeightValue(_: *anyopaque, x: i32, z: i32) i32 {
        return @mod(x *% 7 +% z *% 13, 128);
    }

    fn getWorldTime(p: *anyopaque) i64 {
        return from(p).time;
    }

    fn scheduleLightingUpdate(p: *anyopaque, kind: mc.EnumSkyBlock, a: i32, b: i32, c: i32, d: i32, e: i32, f: i32) void {
        from(p).note(&.{ 1, @backingInt(kind), a, b, c, d, e, f });
    }

    fn markBlocksDirtyVertical(p: *anyopaque, a: i32, b: i32, c: i32, d: i32) void {
        from(p).note(&.{ 2, a, b, c, d });
    }

    // The block entity of a container is made by the block; the harness owns it from here.
    fn setBlockTileEntity(p: *anyopaque, x: i32, y: i32, z: i32, tile: ?*TileEntity) void {
        const h = from(p);
        h.note(&.{ 3, x, y, z });
        h.block_tiles.append(gpa, tile.?) catch @panic("OOM");
        h.chunk.?.setChunkBlockTileEntity(x & 15, y, z & 15, tile.?) catch @panic("OOM");
    }

    fn removeBlockTileEntity(p: *anyopaque, x: i32, y: i32, z: i32) void {
        const h = from(p);
        h.note(&.{ 4, x, y, z });
        h.chunk.?.removeChunkBlockTileEntity(x & 15, y, z & 15);
    }

    fn addLoadedTileEntity(p: *anyopaque, tile: *TileEntity) void {
        from(p).note(&.{5});
        from(p).noteTile(tile);
    }

    fn loadTiles(p: *anyopaque, tiles: []const *TileEntity) void {
        from(p).note(&.{ 6, @intCast(tiles.len) });
        for (tiles) |t| from(p).noteTile(t);
    }

    fn loadEntities(p: *anyopaque, list: []const *Entity) void {
        from(p).note(&.{ 7, @intCast(list.len) });
        for (list) |e| from(p).note(&.{e.entity_id});
    }

    fn unloadEntities(p: *anyopaque, list: []const *Entity) void {
        from(p).note(&.{ 8, @intCast(list.len) });
        for (list) |e| from(p).note(&.{e.entity_id});
    }
};

const terrain_ids = [_]i8{ 1, 3, 1, 3, 79, 20, 0, 8 };

fn terrain(seed: i64) ![]i8 {
    var random: java.Random = .init(seed);
    const blocks = try gpa.alloc(i8, 32768);
    for (0..256) |column| {
        const h: i32 = if (column % 17 == 0) (if (column % 34 == 0) 0 else 128) else 40 + random.nextIntBound(40);
        for (0..128) |y| {
            var id: i8 = 0;
            if (@as(i32, @intCast(y)) < h) {
                id = terrain_ids[@intCast(random.nextIntBound(terrain_ids.len))];
            } else if (random.nextIntBound(50) == 0) {
                id = terrain_ids[@intCast(random.nextIntBound(terrain_ids.len))];
            }
            blocks[column << 7 | y] = id;
        }
    }
    return blocks;
}

fn bytes(s: []const i8) []const u8 {
    return std.mem.sliceAsBytes(s);
}

fn expectIds(r: *const fixture.Record, list: []const *Entity) !void {
    var actual: [64]i32 = undefined;
    for (list, actual[0..list.len]) |e, *id| id.* = e.entity_id;
    var expected: [64]i32 = undefined;
    try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &expected), actual[0..list.len]);
}

fn boxArg(r: *const fixture.Record) mc.AxisAlignedBB {
    return .{ .min_x = r.arg(f64, 1), .min_y = r.arg(f64, 2), .min_z = r.arg(f64, 3), .max_x = r.arg(f64, 4), .max_y = r.arg(f64, 5), .max_z = r.arg(f64, 6) };
}

test "chunk light, blocks, tile entities and entities behave like b1.7.3" {
    const saved = .{ Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify };
    defer Block.blocksList, Block.tickOnLoad, Block.opaqueCubeLookup, Block.isBlockContainer, Block.lightOpacity, Block.canBlockGrass, Block.lightValue, Block.requiresSelfNotify = saved;
    Block.blocksList = @splat(null);
    Block.tickOnLoad = @splat(false);
    Block.opaqueCubeLookup = @splat(false);
    Block.lightOpacity = @splat(0);
    Block.canBlockGrass = @splat(false);
    Block.isBlockContainer = @splat(false);
    Block.lightValue = @splat(0);
    Block.requiresSelfNotify = @splat(false);
    mc.Blocks.clinit();

    var h: Harness = .{};
    defer h.deinit();
    h.attach();

    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var found: std.ArrayList(*Entity) = .empty;
    defer found.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/Chunk.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("opacity")) {
            var expected: [256]i32 = undefined;
            try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[0], &expected), &Block.lightOpacity);
            continue;
        }
        if (r.is("new")) {
            h.clear();
            h.log.clearRetainingCapacity();
            h.world.random_seed = r.arg(i64, 3);
            h.provider.has_no_sky = r.arg(bool, 4);
            const blocks = try terrain(r.arg(i64, 2));
            h.chunk = try Chunk.initBlocks(gpa, &h.world, blocks, r.arg(i32, 0), r.arg(i32, 1));
            h.chunk.?.generateHeightMap();
            continue;
        }
        const c = h.chunk.?;
        if (r.is("state")) {
            try r.expectHashBytes(0, bytes(c.blocks));
            try r.expectHashBytes(1, bytes(c.data.data));
            try r.expectHashBytes(2, bytes(c.skylight_map.data));
            try r.expectHashBytes(3, bytes(c.blocklight_map.data));
            try r.expectHashBytes(4, bytes(c.height_map));
            try r.expect(i32, 5, c.lowest_block_height);
            try r.expect(bool, 6, c.is_modified);
        } else if (r.is("func_1024_c")) {
            c.generateSkylightMap();
            c.func_1014_a();
            c.func_4143_d();
            try h.expectLog(r, 0);
        } else if (r.is("setBlockID")) {
            h.world.multiplayer_world = r.arg(bool, 4);
            h.world.singleplayer_world = r.arg(bool, 4);
            try r.expect(bool, 0, c.setBlockID(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3)));
            try h.expectLog(r, 1);
        } else if (r.is("setBlockIDWithMetadata")) {
            h.world.multiplayer_world = r.arg(bool, 5);
            h.world.singleplayer_world = r.arg(bool, 5);
            try r.expect(bool, 0, c.setBlockIDWithMetadata(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4)));
            try h.expectLog(r, 1);
        } else if (r.is("column")) {
            const x = r.arg(i32, 0);
            const y = r.arg(i32, 1);
            const z = r.arg(i32, 2);
            try r.expect(i32, 0, c.getHeightValue(x, z));
            try r.expect(i32, 1, c.lowest_block_height);
            try r.expect(i32, 2, c.getBlockID(x, y, z));
            try r.expect(i32, 3, c.getBlockMetadata(x, y, z));
            try r.expect(bool, 4, c.canBlockSeeTheSky(x, y, z));
        } else if (r.is("setLightValue")) {
            c.is_modified = false;
            c.setLightValue(@fromBackingInt(@intCast(r.arg(i32, 0))), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4));
            try r.expect(bool, 0, c.is_modified);
        } else if (r.is("setBlockMetadata")) {
            c.is_modified = false;
            c.setBlockMetadata(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3));
            try r.expect(bool, 0, c.is_modified);
        } else if (r.is("getBlockLightValue")) {
            const x = r.arg(i32, 0);
            const y = r.arg(i32, 1);
            const z = r.arg(i32, 2);
            Chunk.is_lit = false;
            try r.expect(i32, 0, c.getBlockLightValue(x, y, z, r.arg(i32, 3)));
            try r.expect(bool, 1, Chunk.is_lit);
            try r.expect(i32, 2, c.getSavedLightValue(@fromBackingInt(@intCast(r.ret(i32, 3))), x, y, z));
        } else if (r.is("getChunkBlockTileEntity") or r.is("addTileEntity")) {
            const x = r.arg(i32, 0);
            const y = r.arg(i32, 1);
            const z = r.arg(i32, 2);
            c.blocks[@intCast(x << 11 | z << 7 | y)] = @intCast(r.arg(i32, 3));
            c.is_chunk_loaded = r.arg(bool, 4);
            if (r.is("getChunkBlockTileEntity")) {
                const t = c.getChunkBlockTileEntity(x, y, z);
                if (t) |tile| h.noteTile(tile);
                try r.expect(bool, 0, t != null);
            } else {
                const t = try h.newSpawner();
                t.x_coord = c.x_position *% 16 +% x;
                t.y_coord = y;
                t.z_coord = c.z_position *% 16 +% z;
                try c.addTileEntity(t);
                h.noteTile(t);
                try r.expect(i32, 0, @intCast(c.chunk_tile_entity_map.count()));
            }
            try h.expectLog(r, 1);
        } else if (r.is("onChunkLoad")) {
            try c.onChunkLoad();
            try r.expect(bool, 0, c.is_chunk_loaded);
            try h.expectLog(r, 1);
        } else if (r.is("removeChunkBlockTileEntity")) {
            c.is_chunk_loaded = r.arg(bool, 3);
            c.removeChunkBlockTileEntity(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
            try r.expect(i32, 0, @intCast(c.chunk_tile_entity_map.count()));
        } else if (r.is("invalidate")) {
            const x = r.arg(i32, 0);
            const y = r.arg(i32, 1);
            const z = r.arg(i32, 2);
            c.is_chunk_loaded = r.arg(bool, 3);
            if (r.arg(bool, 4)) {
                if (c.chunk_tile_entity_map.get(.init(x, y, z))) |t| t.func_31005_i();
            }
            const got = c.getChunkBlockTileEntity(x, y, z);
            if (got) |tile| h.noteTile(tile);
            try r.expect(bool, 0, got != null);
            try r.expect(i32, 1, @intCast(c.chunk_tile_entity_map.count()));
            try h.expectLog(r, 2);
        } else if (r.is("onChunkUnload")) {
            c.onChunkUnload();
            try r.expect(bool, 0, c.is_chunk_loaded);
            try h.expectLog(r, 1);
        } else if (r.is("tiles")) {
            var tiles = c.chunk_tile_entity_map.iterator();
            while (tiles.next()) |node| h.noteTile(node.value);
            try h.expectLog(r, 0);
        } else if (r.is("addEntity")) {
            const e = try gpa.create(Entity);
            const kind: Entity.Kind = switch (r.arg(i32, 0)) {
                0 => .item,
                1 => .falling_sand,
                else => .tnt_primed,
            };
            const x = r.arg(f64, 5);
            const y = r.arg(f64, 3);
            const z = r.arg(f64, 6);
            e.* = .{ .kind = kind, .entity_id = r.arg(i32, 1), .pos_x = r.arg(f64, 2), .pos_y = y, .pos_z = r.arg(f64, 4), .bounding_box = .{ .min_x = x, .min_y = y, .min_z = z, .max_x = x + 1.0, .max_y = y + 1.0, .max_z = z + 1.0 } };
            try h.entities.append(gpa, e);
            c.has_entities = false;
            try c.addEntity(e);
            try r.expect(i32, 0, e.chunk_coord_x);
            try r.expect(i32, 1, e.chunk_coord_y);
            try r.expect(i32, 2, e.chunk_coord_z);
            try r.expect(bool, 3, e.added_to_chunk);
            try r.expect(bool, 4, c.has_entities);
        } else if (r.is("getEntitiesWithinAABBForEntity")) {
            const box = boxArg(r);
            found.clearRetainingCapacity();
            try c.getEntitiesWithinAABBForEntity(gpa, h.entities.items[@intCast(r.arg(i32, 0))], &box, &found);
            try expectIds(r, found.items);
        } else if (r.is("getEntitiesOfTypeWithinAAAB")) {
            const box = boxArg(r);
            found.clearRetainingCapacity();
            switch (r.arg(i32, 0)) {
                0 => try c.getEntitiesOfTypeWithinAAAB(Entity, gpa, &box, &found),
                1 => try c.getEntitiesOfTypeWithinAAAB(mc.EntityItem, gpa, &box, &found),
                else => try c.getEntitiesOfTypeWithinAAAB(Entity.Kind.Type(.tnt_primed), gpa, &box, &found),
            }
            try expectIds(r, found.items);
        } else if (r.is("removeEntity")) {
            c.removeEntity(h.entities.items[@intCast(r.arg(i32, 0))]);
        } else if (r.is("removeEntityAtIndex")) {
            c.removeEntityAtIndex(h.entities.items[@intCast(r.arg(i32, 0))], r.arg(i32, 1));
        } else if (r.is("needsSaving")) {
            h.time = r.arg(i64, 0);
            c.last_save_time = r.arg(i64, 1);
            c.never_save = r.arg(bool, 2);
            c.has_entities = r.arg(bool, 3);
            c.is_modified = r.arg(bool, 4);
            try r.expect(bool, 0, c.needsSaving(r.arg(bool, 5)));
        } else if (r.is("setChunkModified")) {
            c.is_modified = false;
            c.setChunkModified();
            try r.expect(bool, 0, c.is_modified);
        } else if (r.is("func_997_a")) {
            var random = c.getRandomWithSeed(r.arg(i64, 0));
            try r.expect(i64, 0, random.nextLong());
        } else if (r.is("misc")) {
            try r.expect(bool, 0, c.isAtLocation(c.x_position, c.z_position));
            try r.expect(bool, 1, c.isAtLocation(c.z_position +% 1, c.z_position));
            try r.expect(bool, 2, c.isAtLocation(c.x_position, c.z_position +% 1));
            try r.expect(bool, 3, c.isEmpty());
        } else if (r.is("func_25124_i")) {
            var random: java.Random = .init(r.arg(i64, 0));
            random.nextBytes(c.blocks);
            c.removeUnknownBlocks();
            try r.expectHashBytes(0, bytes(c.blocks));
        } else if (r.is("setChunkData")) {
            const src = try gpa.alloc(i8, 90000);
            defer gpa.free(src);
            var random: java.Random = .init(r.arg(i64, 7));
            random.nextBytes(src);
            try r.expect(i32, 0, c.setChunkData(src, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5), r.arg(i32, 6)));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}

test "the server copies chunk data like b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var world: World = .{ .rand = .init(0) };
    var random: java.Random = .init(5150);
    const blocks = try gpa.alloc(i8, 32768);
    random.nextBytes(blocks);
    const c = try Chunk.initBlocks(gpa, &world, blocks, 0, 0);
    defer c.deinit();
    random.nextBytes(c.data.data);
    random.nextBytes(c.blocklight_map.data);
    random.nextBytes(c.skylight_map.data);
    const dest = try gpa.alloc(i8, 90000);
    defer gpa.free(dest);

    var it = fixture.iter(@embedFile("fixtures/Chunk.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("getChunkData")) {
            @memset(dest, 0);
            try r.expect(i32, 0, c.getChunkData(dest, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5), r.arg(i32, 6)));
            try r.expectHashBytes(1, bytes(dest));
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
