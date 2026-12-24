const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const World = mc.World;
const Manager = mc.PlayerManager;
const Provider = mc.ChunkProviderServer;
const EntityPlayerMP = mc.ItemInWorldManager.EntityPlayerMP;
const Packet = mc.Packet53BlockChange.Base;

var log: std.ArrayList(i32) = .empty;

fn note(values: []const i32) void {
    log.appendSlice(std.testing.allocator, values) catch @panic("OOM");
}

const Handler = struct {
    id: i32,

    fn send(p: *anyopaque, packet: *Packet) anyerror!void {
        const h: *Handler = @ptrCast(@alignCast(p));
        const id = packet.getPacketId();
        note(&.{ h.id, id });
        switch (id) {
            50 => {
                const c = oop.cast(mc.Packet50PreChunk, packet);
                note(&.{ c.x_position, c.y_position, @intFromBool(c.mode) });
            },
            51 => {
                const c = oop.cast(mc.Packet51MapChunk, packet);
                note(&.{ c.x_position, c.y_position, c.z_position, c.x_size, c.y_size, c.z_size });
            },
            52 => {
                const c = oop.cast(mc.Packet52MultiBlockChange, packet);
                note(&.{ c.x_position, c.z_position, c.size });
                for (0..@intCast(c.size)) |i| note(&.{ c.coordinate_array.?[i], c.type_array.?[i], c.metadata_array.?[i] });
            },
            53 => {
                const c = oop.cast(mc.Packet53BlockChange, packet);
                note(&.{ c.x_position, c.y_position, c.z_position, c.type, c.metadata });
            },
            130 => {
                const c = oop.cast(mc.Packet130UpdateSign, packet);
                note(&.{ c.x_position, c.y_position, c.z_position });
            },
            else => return error.UnexpectedPacket,
        }
    }
};

const Harness = struct {
    world: World,
    server: Provider.WorldServer = undefined,
    chunk: *mc.Chunk = undefined,
    vtable: World.Hooks.VTable = undefined,
    light_vtable: World.LightHooks.VTable = undefined,

    fn attach(h: *Harness) void {
        h.vtable.getBlockId = getBlockId;
        h.vtable.getBlockMetadata = getBlockMetadata;
        h.vtable.getBlockTileEntity = getBlockTileEntity;
        h.light_vtable.getChunkFromChunkCoords = getChunk;
        h.world.hooks = .{ .ptr = h, .vtable = &h.vtable };
        h.world.light_hooks = .{ .ptr = h, .vtable = &h.light_vtable };
    }
    fn getChunk(p: *anyopaque, _: i32, _: i32) *mc.Chunk {
        const h: *Harness = @ptrCast(@alignCast(p));
        return h.chunk;
    }
    fn getBlockId(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const h: *Harness = @ptrCast(@alignCast(p));
        return h.chunk.getBlockID(x & 15, y, z & 15);
    }
    fn getBlockMetadata(p: *anyopaque, x: i32, y: i32, z: i32) i32 {
        const h: *Harness = @ptrCast(@alignCast(p));
        return h.chunk.getBlockMetadata(x & 15, y, z & 15);
    }
    fn getBlockTileEntity(p: *anyopaque, x: i32, y: i32, z: i32) ?*mc.TileEntity {
        const h: *Harness = @ptrCast(@alignCast(p));
        for (h.world.loaded_tile_entity_list.items) |t| {
            if (t.x_coord == x and t.y_coord == y and t.z_coord == z) return t;
        }
        return null;
    }
    fn worldManager(p: *anyopaque, _: i32) *Provider.WorldServer {
        const h: *Harness = @ptrCast(@alignCast(p));
        return &h.server;
    }
};

const Loaded = std.AutoArrayHashMapUnmanaged(i64, void);

fn put(out: *std.ArrayList(u8), comptime T: type, v: T) !void {
    var b: [@sizeOf(T)]u8 = undefined;
    std.mem.writeInt(T, &b, v, .big);
    try out.appendSlice(std.testing.allocator, &b);
}

fn state(out: *std.ArrayList(u8), manager: *Manager, players: []EntityPlayerMP, provider: *Provider, loaded: *Loaded) !void {
    const gpa = std.testing.allocator;
    out.clearRetainingCapacity();
    try put(out, i32, @intCast(manager.players.items.len));
    for (manager.players.items) |p| try put(out, i32, p.base.base.base.entity_id);
    for (players) |*p| {
        try put(out, i32, @intCast(p.loaded_chunks.items.len));
        for (p.loaded_chunks.items) |c| {
            try put(out, i32, c.chunk_x_pos);
            try put(out, i32, c.chunk_z_pos);
        }
        try put(out, i32, @intCast(p.field_420_ah.count()));
    }
    try put(out, i32, manager.player_instances.num_hash_elements);
    try put(out, i32, @intCast(manager.player_instances_to_update.items.len));
    for (manager.player_instances_to_update.items) |i| {
        for ([_]i32{ i.chunk_x, i.chunk_z, i.num_blocks_to_update, i.min_x, i.max_x, i.min_y, i.max_y, i.min_z, i.max_z }) |v| try put(out, i32, v);
        for (i.blocks_to_update[0..@intCast(i.num_blocks_to_update)]) |b| try put(out, i32, b);
    }

    var dropped: std.ArrayList(i32) = .empty;
    defer dropped.deinit(gpa);
    var it = provider.field_725_a.iterator();
    while (it.next()) |node| try dropped.append(gpa, node.key);
    std.mem.sort(i32, dropped.items, {}, std.sort.asc(i32));
    try put(out, i32, @intCast(dropped.items.len));
    for (dropped.items) |k| try put(out, i32, k);

    // The keys of every instance there has been, which is what was asked of loadChunk.
    for (manager.player_instances.hash_array) |head| {
        var e = head;
        while (e) |entry| : (e = entry.next_entry) {
            const i: *mc.PlayerInstance = @ptrCast(@alignCast(entry.value));
            try loaded.put(gpa, (@as(i64, i.chunk_x) << 32) | @as(i64, @as(u32, @bitCast(i.chunk_z))), {});
        }
    }
    const keys = try gpa.dupe(i64, loaded.keys());
    defer gpa.free(keys);
    std.mem.sort(i64, keys, {}, std.sort.asc(i64));
    try put(out, i32, @intCast(keys.len));
    for (keys) |k| try put(out, i64, k);
}

test "PlayerManager and PlayerInstance stream chunks and block changes as b1.7.3 does" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    defer log.deinit(gpa);

    mc.Material.clinit();
    const saved_blocks = mc.Block.blocksList;
    defer mc.Block.blocksList = saved_blocks;
    mc.Block.blocksList = @splat(null);
    mc.Blocks.clinit();

    var h: Harness = .{ .world = .{ .gpa = gpa, .rand = .init(0) } };
    defer h.world.loaded_tile_entity_list.deinit(gpa);
    defer for (h.world.loaded_tile_entity_list.items) |t| t.destroy(gpa);
    h.attach();
    h.server = .{ .base = &h.world, .spawn_point = .init(8, 64, -8) };

    const blocks = try gpa.alloc(i8, 32768);
    @memset(blocks, 0);
    h.chunk = try mc.Chunk.initBlocks(gpa, &h.world, blocks, 0, 0);
    defer h.chunk.deinit();

    var provider: Provider = try .init(gpa, &h.server, null, null);
    defer provider.deinit();
    h.server.chunk_provider_server = &provider;

    const server: mc.PlayerManager.MinecraftServer = .{ .ptr = &h, .getWorldManagerFn = Harness.worldManager };
    const manager = try Manager.init(gpa, server, 0, 3);
    defer manager.deinit();

    var handlers = [_]Handler{ .{ .id = 0 }, .{ .id = 1 }, .{ .id = 2 } };
    var players: [3]EntityPlayerMP = undefined;
    for (&players, &handlers, 1..) |*p, *handler, id| {
        p.* = .{ .player_net_server_handler = .{ .ptr = handler, .sendPacketFn = Handler.send } };
        p.base.base.base.entity_id = @intCast(id);
    }
    defer for (&players) |*p| {
        p.loaded_chunks.deinit(gpa);
        p.field_420_ah.deinit(gpa);
    };

    var loaded: Loaded = .empty;
    defer loaded.deinit(gpa);
    var bytes: std.ArrayList(u8) = .empty;
    defer bytes.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/PlayerManager.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        log.clearRetainingCapacity();
        var threw = false;
        var player: ?usize = null;
        if (r.is("chunk")) {
            var buf: [32768]i8 = undefined;
            @memcpy(h.chunk.blocks, fixture.parseArray(i8, r.args[0], &buf));
            for (0..16) |x| {
                for (0..128) |y| {
                    for (0..16) |z| h.chunk.data.setNibble(@intCast(x), @intCast(y), @intCast(z), @intCast((x + y * 3 + z * 7) & 15));
                }
            }
            continue;
        } else if (r.is("tile")) {
            const tile: *mc.TileEntity = if (r.arg(bool, 3))
                &(try mc.TileEntityChest.init(gpa)).base
            else
                &(try mc.TileEntitySign.init(gpa)).base;
            tile.x_coord = r.arg(i32, 0);
            tile.y_coord = r.arg(i32, 1);
            tile.z_coord = r.arg(i32, 2);
            tile.world_obj = &h.world;
            try h.world.loaded_tile_entity_list.append(gpa, tile);
            continue;
        } else if (r.is("init")) {
            if (Manager.init(gpa, server, 0, r.arg(i32, 0))) |other| {
                defer other.deinit();
                try r.expect(bool, 0, false);
                try r.expect(i32, 1, other.getMaxTrackingDistance());
            } else |_| try r.expect(bool, 0, true);
            continue;
        } else if (r.is("add") or r.is("move")) {
            player = @intCast(r.arg(i32, 0));
            const p = &players[player.?];
            p.base.base.base.pos_x = r.arg(f64, 1);
            p.base.base.base.pos_z = r.arg(f64, 2);
            const result = if (r.is("add")) manager.addPlayer(p) else manager.func_543_c(p);
            result catch |e| {
                if (e != error.PlayerAlreadyInChunk) return e;
                threw = true;
            };
        } else if (r.is("remove")) {
            player = @intCast(r.arg(i32, 0));
            try manager.removePlayer(&players[player.?]);
        } else if (r.is("mark")) {
            try manager.markBlockNeedsUpdate(r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2));
        } else if (r.is("update")) {
            try manager.updatePlayerInstances();
        } else if (r.is("forget")) {
            const p = &players[@intCast(r.arg(i32, 0))];
            _ = p.field_420_ah.remove(gpa, .init(r.arg(i32, 1), r.arg(i32, 2)));
        } else {
            try cov.skip(gpa, &rec);
            continue;
        }

        try r.expect(bool, 0, threw);
        const expected = try gpa.alloc(i32, 8192);
        defer gpa.free(expected);
        try std.testing.expectEqualSlices(i32, fixture.parseArray(i32, r.rets[1], expected), log.items);
        try state(&bytes, manager, &players, &provider, &loaded);
        try r.expectHashBytes(2, bytes.items);
        if (player) |i| {
            try r.expect(f64, 3, players[i].field_9155_d);
            try r.expect(f64, 4, players[i].field_9154_e);
        }
    }
    try cov.finish();
}
