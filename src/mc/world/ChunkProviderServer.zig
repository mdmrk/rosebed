const std = @import("std");

const java = @import("java");
const oop = java.oop;

const TileEntity = @import("../block/TileEntity.zig");
const ChunkCoordIntPair = @import("../util/ChunkCoordIntPair.zig");
const ChunkCoordinates = @import("../util/ChunkCoordinates.zig");
const IProgressUpdate = @import("../util/IProgressUpdate.zig");
const Chunk = @import("Chunk.zig");
const EmptyChunk = @import("EmptyChunk.zig");
const IChunkLoader = @import("IChunkLoader.zig");
const IChunkProvider = @import("IChunkProvider.zig");
const World = @import("World.zig");

const ChunkProviderServer = @This();

// TODO(port: server-2) what the provider asks of a WorldServer.
pub const WorldServer = struct {
    base: *World,
    level_saving: bool = false,
    spawn_point: ChunkCoordinates = .zero,
    chunk_provider_server: ?*ChunkProviderServer = null,

    pub fn getSpawnPoint(self: *const WorldServer) ChunkCoordinates {
        return self.spawn_point;
    }

    // The tiles of the box, upper bounds excluded; the caller frees the list.
    pub fn getTileEntityList(self: *const WorldServer, gpa: std.mem.Allocator, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32) !std.ArrayList(*TileEntity) {
        var list: std.ArrayList(*TileEntity) = .empty;
        errdefer list.deinit(gpa);
        for (self.base.loaded_tile_entity_list.items) |tile| {
            if (tile.x_coord >= x0 and tile.y_coord >= y0 and tile.z_coord >= z0 and tile.x_coord < x1 and tile.y_coord < y1 and tile.z_coord < z1) {
                try list.append(gpa, tile);
            }
        }
        return list;
    }
};

const DroppedSet = java.HashSet(i32, java.IntegerContext);
const ChunkMap = java.HashMap(i32, *Chunk, java.IntegerContext);

// Stands in for the garbage collector: the provider owns its containers and its chunks.
gpa: std.mem.Allocator,
field_725_a: DroppedSet = .empty,
dummy_chunk: *Chunk,
server_chunk_generator: ?IChunkProvider,
field_729_d: ?IChunkLoader,
chunk_load_override: bool = false,
id2_chunk_map: ChunkMap = .empty,
field_727_f: std.ArrayList(*Chunk) = .empty,
world: *WorldServer,

/// java: ChunkProviderServer.<init>(LWorldServer;LIChunkLoader;LIChunkProvider;)V
pub fn init(gpa: std.mem.Allocator, world: *WorldServer, loader: ?IChunkLoader, generator: ?IChunkProvider) !ChunkProviderServer {
    const blocks = try gpa.alloc(i8, 32768);
    @memset(blocks, 0);
    const dummy = EmptyChunk.initBlocks(gpa, world.base, blocks, 0, 0) catch |err| {
        gpa.free(blocks);
        return err;
    };
    return .{ .gpa = gpa, .dummy_chunk = &dummy.base, .world = world, .field_729_d = loader, .server_chunk_generator = generator };
}

pub fn deinit(self: *ChunkProviderServer) void {
    for (self.field_727_f.items) |chunk| {
        if (chunk != self.dummy_chunk) chunk.deinit();
    }
    self.dummy_chunk.deinit();
    self.field_727_f.deinit(self.gpa);
    self.id2_chunk_map.deinit(self.gpa);
    self.field_725_a.deinit(self.gpa);
}

pub fn iface(self: *ChunkProviderServer) IChunkProvider {
    return .from(ChunkProviderServer, self);
}

/// java: ChunkProviderServer.chunkExists(II)Z
pub fn chunkExists(self: *ChunkProviderServer, x: i32, z: i32) bool {
    return self.id2_chunk_map.containsKey(ChunkCoordIntPair.chunkXZ2Int(x, z));
}

/// java: ChunkProviderServer.func_374_c(II)V
pub fn func_374_c(self: *ChunkProviderServer, x: i32, z: i32) !void {
    const spawn = self.world.getSpawnPoint();
    const dx = x *% 16 +% 8 -% spawn.x;
    const dz = z *% 16 +% 8 -% spawn.z;
    const radius = 128;
    if (dx < -radius or dx > radius or dz < -radius or dz > radius) {
        _ = try self.field_725_a.add(self.gpa, ChunkCoordIntPair.chunkXZ2Int(x, z));
    }
}

/// java: ChunkProviderServer.loadChunk(II)LChunk;
pub fn loadChunk(self: *ChunkProviderServer, gpa: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
    const key = ChunkCoordIntPair.chunkXZ2Int(x, z);
    _ = self.field_725_a.remove(self.gpa, key);
    if (self.id2_chunk_map.get(key)) |chunk| return chunk;

    const chunk = (try self.func_4063_e(gpa, x, z)) orelse
        if (self.server_chunk_generator) |generator| try generator.provideChunk(gpa, x, z) else self.dummy_chunk;

    {
        errdefer if (chunk != self.dummy_chunk) chunk.deinit();
        try self.field_727_f.ensureUnusedCapacity(self.gpa, 1);
        _ = try self.id2_chunk_map.put(self.gpa, key, chunk);
        self.field_727_f.appendAssumeCapacity(chunk);
    }
    oop.virtual(Chunk, "func_4143_d", chunk, .{});
    try oop.virtual(Chunk, "onChunkLoad", chunk, .{});

    if (!chunk.is_terrain_populated and self.chunkExists(x +% 1, z +% 1) and self.chunkExists(x, z +% 1) and self.chunkExists(x +% 1, z)) {
        try self.populate(self.iface(), x, z);
    }

    if (self.chunkExists(x -% 1, z) and !(try self.provideChunk(gpa, x -% 1, z)).is_terrain_populated and self.chunkExists(x -% 1, z +% 1) and self.chunkExists(x, z +% 1) and self.chunkExists(x -% 1, z)) {
        try self.populate(self.iface(), x -% 1, z);
    }

    if (self.chunkExists(x, z -% 1) and !(try self.provideChunk(gpa, x, z -% 1)).is_terrain_populated and self.chunkExists(x +% 1, z -% 1) and self.chunkExists(x, z -% 1) and self.chunkExists(x +% 1, z)) {
        try self.populate(self.iface(), x, z -% 1);
    }

    if (self.chunkExists(x -% 1, z -% 1) and !(try self.provideChunk(gpa, x -% 1, z -% 1)).is_terrain_populated and self.chunkExists(x -% 1, z -% 1) and self.chunkExists(x, z -% 1) and self.chunkExists(x -% 1, z)) {
        try self.populate(self.iface(), x -% 1, z -% 1);
    }

    return chunk;
}

// The server's IChunkProvider calls this one loadChunk.
pub fn prepareChunk(self: *ChunkProviderServer, gpa: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
    return self.loadChunk(gpa, x, z);
}

/// java: ChunkProviderServer.provideChunk(II)LChunk;
pub fn provideChunk(self: *ChunkProviderServer, gpa: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
    if (self.id2_chunk_map.get(ChunkCoordIntPair.chunkXZ2Int(x, z))) |chunk| return chunk;
    if (!self.world.base.finding_spawn_point and !self.chunk_load_override) return self.dummy_chunk;
    return self.loadChunk(gpa, x, z);
}

/// java: ChunkProviderServer.func_4063_e(II)LChunk;
fn func_4063_e(self: *ChunkProviderServer, gpa: std.mem.Allocator, x: i32, z: i32) error{OutOfMemory}!?*Chunk {
    const loader = self.field_729_d orelse return null;
    const chunk = loader.loadChunk(gpa, self.world.base, x, z) catch |err| {
        try report(err);
        return null;
    };
    if (chunk) |c| c.last_save_time = self.world.base.getWorldTime();
    return chunk;
}

// Java prints the stack trace and goes on; running out of memory is not an Exception there.
fn report(err: anyerror) error{OutOfMemory}!void {
    if (err == error.OutOfMemory) return error.OutOfMemory;
    std.log.warn("{t}", .{err});
}

/// java: ChunkProviderServer.func_375_a(LChunk;)V
fn func_375_a(self: *ChunkProviderServer, chunk: *Chunk) error{OutOfMemory}!void {
    const loader = self.field_729_d orelse return;
    loader.saveExtraChunkData(self.world.base, chunk) catch |err| try report(err);
}

/// java: ChunkProviderServer.func_373_b(LChunk;)V
fn func_373_b(self: *ChunkProviderServer, chunk: *Chunk) error{OutOfMemory}!void {
    const loader = self.field_729_d orelse return;
    chunk.last_save_time = self.world.base.getWorldTime();
    loader.saveChunk(self.world.base, chunk) catch |err| try report(err);
}

/// java: ChunkProviderServer.populate(LIChunkProvider;II)V
pub fn populate(self: *ChunkProviderServer, provider: IChunkProvider, x: i32, z: i32) anyerror!void {
    const chunk = try self.provideChunk(self.gpa, x, z);
    if (!chunk.is_terrain_populated) {
        chunk.is_terrain_populated = true;
        if (self.server_chunk_generator) |generator| {
            try generator.populate(provider, x, z);
            oop.virtual(Chunk, "setChunkModified", chunk, .{});
        }
    }
}

/// java: ChunkProviderServer.saveChunks(ZLIProgressUpdate;)Z
pub fn saveChunks(self: *ChunkProviderServer, all: bool, _: ?IProgressUpdate) error{OutOfMemory}!bool {
    var saved: i32 = 0;

    var i: usize = 0;
    while (i < self.field_727_f.items.len) : (i += 1) {
        const chunk = self.field_727_f.items[i];
        if (all and !chunk.never_save) try self.func_375_a(chunk);

        if (oop.virtual(Chunk, "needsSaving", chunk, .{all})) {
            try self.func_373_b(chunk);
            chunk.is_modified = false;
            saved += 1;
            if (saved == 24 and !all) return false;
        }
    }

    if (all) {
        const loader = self.field_729_d orelse return true;
        loader.saveExtraData();
    }

    return true;
}

// The interface's unload100OldestChunks.
/// java: ChunkProviderServer.func_361_a()Z
pub fn unload100OldestChunks(self: *ChunkProviderServer) anyerror!bool {
    if (!self.world.level_saving) {
        for (0..100) |_| {
            if (self.field_725_a.count() != 0) {
                var it = self.field_725_a.iterator();
                const key = it.next().?.key;
                const chunk = self.id2_chunk_map.get(key).?;
                oop.virtual(Chunk, "onChunkUnload", chunk, .{});
                try self.func_373_b(chunk);
                try self.func_375_a(chunk);
                _ = self.field_725_a.remove(self.gpa, key);
                _ = self.id2_chunk_map.remove(self.gpa, key);
                if (std.mem.findScalar(*Chunk, self.field_727_f.items, chunk)) |at| _ = self.field_727_f.orderedRemove(at);
                if (chunk != self.dummy_chunk) chunk.deinit();
            }
        }

        if (self.field_729_d) |loader| loader.func_814_a();
    }

    return self.server_chunk_generator.?.unload100OldestChunks();
}

// The interface's canSave.
/// java: ChunkProviderServer.func_364_b()Z
pub fn canSave(self: *ChunkProviderServer) bool {
    return !self.world.level_saving;
}

// The server's IChunkProvider has no makeString.
pub fn makeString(_: *ChunkProviderServer) []const u8 {
    return "";
}
