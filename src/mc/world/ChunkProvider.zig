const std = @import("std");

const java = @import("java");
const oop = java.oop;

const ChunkCoordIntPair = @import("../util/ChunkCoordIntPair.zig");
const IProgressUpdate = @import("../util/IProgressUpdate.zig");
const Chunk = @import("Chunk.zig");
const EmptyChunk = @import("EmptyChunk.zig");
const IChunkLoader = @import("IChunkLoader.zig");
const IChunkProvider = @import("IChunkProvider.zig");
const World = @import("World.zig");

const ChunkProvider = @This();

const DroppedSet = java.HashSet(i32, java.IntegerContext);
const ChunkMap = java.HashMap(i32, *Chunk, java.IntegerContext);

// Stands in for the garbage collector: the provider owns its containers and its chunks.
gpa: std.mem.Allocator,
dropped_chunks_set: DroppedSet = .empty,
field_28064_b: *Chunk,
chunk_provider: ?IChunkProvider,
chunk_loader: ?IChunkLoader,
chunk_map: ChunkMap = .empty,
chunk_list: std.ArrayList(*Chunk) = .empty,
field_28066_g: *World,
string_buffer: [64]u8 = undefined,

/// java: ChunkProvider.<init>(LWorld;LIChunkLoader;LIChunkProvider;)V
pub fn init(gpa: std.mem.Allocator, world: *World, loader: ?IChunkLoader, provider: ?IChunkProvider) !ChunkProvider {
    const blocks = try gpa.alloc(i8, 32768);
    @memset(blocks, 0);
    const empty = EmptyChunk.initBlocks(gpa, world, blocks, 0, 0) catch |err| {
        gpa.free(blocks);
        return err;
    };
    return .{ .gpa = gpa, .field_28064_b = &empty.base, .field_28066_g = world, .chunk_loader = loader, .chunk_provider = provider };
}

pub fn deinit(self: *ChunkProvider) void {
    for (self.chunk_list.items) |chunk| {
        if (chunk != self.field_28064_b) chunk.deinit();
    }
    self.field_28064_b.deinit();
    self.chunk_list.deinit(self.gpa);
    self.chunk_map.deinit(self.gpa);
    self.dropped_chunks_set.deinit(self.gpa);
}

pub fn iface(self: *ChunkProvider) IChunkProvider {
    return .from(ChunkProvider, self);
}

/// java: ChunkProvider.chunkExists(II)Z
pub fn chunkExists(self: *ChunkProvider, x: i32, z: i32) bool {
    return self.chunk_map.containsKey(ChunkCoordIntPair.chunkXZ2Int(x, z));
}

/// java: ChunkProvider.prepareChunk(II)LChunk;
pub fn prepareChunk(self: *ChunkProvider, gpa: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
    const key = ChunkCoordIntPair.chunkXZ2Int(x, z);
    _ = self.dropped_chunks_set.remove(self.gpa, key);
    if (self.chunk_map.get(key)) |chunk| return chunk;

    const chunk = (try self.loadChunkFromFile(gpa, x, z)) orelse
        if (self.chunk_provider) |provider| try provider.provideChunk(gpa, x, z) else self.field_28064_b;

    {
        errdefer if (chunk != self.field_28064_b) chunk.deinit();
        try self.chunk_list.ensureUnusedCapacity(self.gpa, 1);
        _ = try self.chunk_map.put(self.gpa, key, chunk);
        self.chunk_list.appendAssumeCapacity(chunk);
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

/// java: ChunkProvider.provideChunk(II)LChunk;
pub fn provideChunk(self: *ChunkProvider, gpa: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
    return self.chunk_map.get(ChunkCoordIntPair.chunkXZ2Int(x, z)) orelse self.prepareChunk(gpa, x, z);
}

/// java: ChunkProvider.loadChunkFromFile(II)LChunk;
fn loadChunkFromFile(self: *ChunkProvider, gpa: std.mem.Allocator, x: i32, z: i32) error{OutOfMemory}!?*Chunk {
    const loader = self.chunk_loader orelse return null;
    const chunk = loader.loadChunk(gpa, self.field_28066_g, x, z) catch |err| {
        try report(err);
        return null;
    };
    if (chunk) |c| c.last_save_time = self.field_28066_g.getWorldTime();
    return chunk;
}

// Java prints the stack trace and goes on; running out of memory is not an Exception there.
fn report(err: anyerror) error{OutOfMemory}!void {
    if (err == error.OutOfMemory) return error.OutOfMemory;
    std.log.scoped(.stack_trace).warn("{t}", .{err});
}

/// java: ChunkProvider.func_28063_a(LChunk;)V
fn func_28063_a(self: *ChunkProvider, chunk: *Chunk) error{OutOfMemory}!void {
    const loader = self.chunk_loader orelse return;
    loader.saveExtraChunkData(self.field_28066_g, chunk) catch |err| try report(err);
}

/// java: ChunkProvider.func_28062_b(LChunk;)V
fn func_28062_b(self: *ChunkProvider, chunk: *Chunk) !void {
    const loader = self.chunk_loader orelse return;
    chunk.last_save_time = self.field_28066_g.getWorldTime();
    loader.saveChunk(self.field_28066_g, chunk) catch |err| switch (err) {
        // MinecraftException is not an IOException, so it gets past this catch.
        error.SessionLockFailed, error.SaveAccessedElsewhere => return err,
        else => try report(err),
    };
}

/// java: ChunkProvider.populate(LIChunkProvider;II)V
pub fn populate(self: *ChunkProvider, provider: IChunkProvider, x: i32, z: i32) anyerror!void {
    const chunk = try self.provideChunk(self.gpa, x, z);
    if (!chunk.is_terrain_populated) {
        chunk.is_terrain_populated = true;
        if (self.chunk_provider) |generator| {
            try generator.populate(provider, x, z);
            oop.virtual(Chunk, "setChunkModified", chunk, .{});
        }
    }
}

/// java: ChunkProvider.saveChunks(ZLIProgressUpdate;)Z
pub fn saveChunks(self: *ChunkProvider, all: bool, _: ?IProgressUpdate) anyerror!bool {
    var saved: i32 = 0;

    var i: usize = 0;
    while (i < self.chunk_list.items.len) : (i += 1) {
        const chunk = self.chunk_list.items[i];
        if (all and !chunk.never_save) try self.func_28063_a(chunk);

        if (oop.virtual(Chunk, "needsSaving", chunk, .{all})) {
            try self.func_28062_b(chunk);
            chunk.is_modified = false;
            saved += 1;
            if (saved == 24 and !all) return false;
        }
    }

    if (all) {
        const loader = self.chunk_loader orelse return true;
        loader.saveExtraData();
    }

    return true;
}

/// java: ChunkProvider.unload100OldestChunks()Z
pub fn unload100OldestChunks(self: *ChunkProvider) anyerror!bool {
    for (0..100) |_| {
        if (self.dropped_chunks_set.count() != 0) {
            var it = self.dropped_chunks_set.iterator();
            const key = it.next().?.key;
            const chunk = self.chunk_map.get(key).?;
            oop.virtual(Chunk, "onChunkUnload", chunk, .{});
            try self.func_28062_b(chunk);
            try self.func_28063_a(chunk);
            _ = self.dropped_chunks_set.remove(self.gpa, key);
            _ = self.chunk_map.remove(self.gpa, key);
            if (std.mem.findScalar(*Chunk, self.chunk_list.items, chunk)) |at| _ = self.chunk_list.orderedRemove(at);
            if (chunk != self.field_28064_b) chunk.deinit();
        }
    }

    if (self.chunk_loader) |loader| loader.func_814_a();

    return self.chunk_provider.?.unload100OldestChunks();
}

/// java: ChunkProvider.canSave()Z
pub fn canSave(_: *ChunkProvider) bool {
    return true;
}

/// java: ChunkProvider.makeString()Ljava/lang/String;
pub fn makeString(self: *ChunkProvider) []const u8 {
    return std.fmt.bufPrint(&self.string_buffer, "ServerChunkCache: {d} Drop: {d}", .{ self.chunk_map.count(), self.dropped_chunks_set.count() }) catch unreachable;
}
