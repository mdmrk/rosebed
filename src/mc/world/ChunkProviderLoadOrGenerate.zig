const std = @import("std");

const java = @import("java");
const int = java.int;
const oop = java.oop;

const IProgressUpdate = @import("../util/IProgressUpdate.zig");
const Chunk = @import("Chunk.zig");
const IChunkLoader = @import("IChunkLoader.zig");
const IChunkProvider = @import("IChunkProvider.zig");
const World = @import("World.zig");

const ChunkProviderLoadOrGenerate = @This();

// Stands in for the garbage collector. A replaced chunk can still be the last queried one, so
// every chunk taken in lives as long as the provider.
gpa: std.mem.Allocator,
owned: std.ArrayList(*Chunk) = .empty,
// Java's constructor sets nothing: whoever makes one fills these in.
blank_chunk: ?*Chunk = null,
chunk_provider: ?IChunkProvider = null,
chunk_loader: ?IChunkLoader = null,
chunks: []?*Chunk = &.{},
world_obj: ?*World = null,
last_queried_chunk_x_pos: i32 = 0,
last_queried_chunk_z_pos: i32 = 0,
last_queried_chunk: ?*Chunk = null,
cur_chunk_x: i32 = 0,
cur_chunk_y: i32 = 0,
string_buffer: [32]u8 = undefined,

/// java: ChunkProviderLoadOrGenerate.<init>()V
pub fn init(gpa: std.mem.Allocator) ChunkProviderLoadOrGenerate {
    return .{ .gpa = gpa };
}

// `chunks` and `blank_chunk` belong to whoever set them.
pub fn deinit(self: *ChunkProviderLoadOrGenerate) void {
    for (self.owned.items) |chunk| chunk.deinit();
    self.owned.deinit(self.gpa);
}

pub fn iface(self: *ChunkProviderLoadOrGenerate) IChunkProvider {
    return .from(ChunkProviderLoadOrGenerate, self);
}

/// java: ChunkProviderLoadOrGenerate.setCurrentChunkOver(II)V
pub fn setCurrentChunkOver(self: *ChunkProviderLoadOrGenerate, x: i32, z: i32) void {
    self.cur_chunk_x = x;
    self.cur_chunk_y = z;
}

/// java: ChunkProviderLoadOrGenerate.canChunkExist(II)Z
pub fn canChunkExist(self: *ChunkProviderLoadOrGenerate, x: i32, z: i32) bool {
    const radius = 15;
    return x >= self.cur_chunk_x -% radius and z >= self.cur_chunk_y -% radius and x <= self.cur_chunk_x +% radius and z <= self.cur_chunk_y +% radius;
}

fn slotIndex(x: i32, z: i32) usize {
    return @intCast((x & 31) + (z & 31) * 32);
}

/// java: ChunkProviderLoadOrGenerate.chunkExists(II)Z
pub fn chunkExists(self: *ChunkProviderLoadOrGenerate, x: i32, z: i32) bool {
    if (!self.canChunkExist(x, z)) return false;
    if (x == self.last_queried_chunk_x_pos and z == self.last_queried_chunk_z_pos and self.last_queried_chunk != null) return true;

    const chunk = self.chunks[slotIndex(x, z)] orelse return false;
    return chunk == self.blank_chunk or oop.virtual(Chunk, "isAtLocation", chunk, .{ x, z });
}

/// java: ChunkProviderLoadOrGenerate.prepareChunk(II)LChunk;
pub fn prepareChunk(self: *ChunkProviderLoadOrGenerate, gpa: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
    return self.provideChunk(gpa, x, z);
}

/// java: ChunkProviderLoadOrGenerate.provideChunk(II)LChunk;
pub fn provideChunk(self: *ChunkProviderLoadOrGenerate, gpa: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
    if (x == self.last_queried_chunk_x_pos and z == self.last_queried_chunk_z_pos) {
        if (self.last_queried_chunk) |last| return last;
    }
    if (!self.world_obj.?.finding_spawn_point and !self.canChunkExist(x, z)) return self.blank_chunk.?;

    const at = slotIndex(x, z);
    if (!self.chunkExists(x, z)) {
        if (self.chunks[at]) |old| {
            oop.virtual(Chunk, "onChunkUnload", old, .{});
            try self.saveChunk(self.chunks[at].?);
            try self.saveExtraChunkData(self.chunks[at].?);
        }

        try self.owned.ensureUnusedCapacity(self.gpa, 1);
        var loaded = try self.func_542_c(gpa, x, z);
        if (loaded == null) {
            if (self.chunk_provider) |generator| {
                loaded = try generator.provideChunk(gpa, x, z);
                loaded.?.removeUnknownBlocks();
            } else {
                loaded = self.blank_chunk;
            }
        }
        const chunk = loaded.?;
        if (chunk != self.blank_chunk and std.mem.findScalar(*Chunk, self.owned.items, chunk) == null) {
            // The generator may have filled the list since the reservation.
            try self.owned.append(self.gpa, chunk);
        }

        self.chunks[at] = chunk;
        oop.virtual(Chunk, "func_4143_d", chunk, .{});
        if (self.chunks[at]) |current| try oop.virtual(Chunk, "onChunkLoad", current, .{});

        if (!self.chunks[at].?.is_terrain_populated and self.chunkExists(x +% 1, z +% 1) and self.chunkExists(x, z +% 1) and self.chunkExists(x +% 1, z)) {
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
    }

    self.last_queried_chunk_x_pos = x;
    self.last_queried_chunk_z_pos = z;
    self.last_queried_chunk = self.chunks[at];
    return self.chunks[at].?;
}

/// java: ChunkProviderLoadOrGenerate.func_542_c(II)LChunk;
fn func_542_c(self: *ChunkProviderLoadOrGenerate, gpa: std.mem.Allocator, x: i32, z: i32) error{OutOfMemory}!?*Chunk {
    const loader = self.chunk_loader orelse return self.blank_chunk;
    const chunk = loader.loadChunk(gpa, self.world_obj.?, x, z) catch |err| {
        try report(err);
        return self.blank_chunk;
    };
    if (chunk) |c| c.last_save_time = self.world_obj.?.getWorldTime();
    return chunk;
}

// Java prints the stack trace and goes on; running out of memory is not an Exception there.
fn report(err: anyerror) error{OutOfMemory}!void {
    if (err == error.OutOfMemory) return error.OutOfMemory;
    std.log.warn("{t}", .{err});
}

/// java: ChunkProviderLoadOrGenerate.saveExtraChunkData(LChunk;)V
fn saveExtraChunkData(self: *ChunkProviderLoadOrGenerate, chunk: *Chunk) error{OutOfMemory}!void {
    const loader = self.chunk_loader orelse return;
    loader.saveExtraChunkData(self.world_obj.?, chunk) catch |err| try report(err);
}

/// java: ChunkProviderLoadOrGenerate.saveChunk(LChunk;)V
fn saveChunk(self: *ChunkProviderLoadOrGenerate, chunk: *Chunk) error{OutOfMemory}!void {
    const loader = self.chunk_loader orelse return;
    chunk.last_save_time = self.world_obj.?.getWorldTime();
    loader.saveChunk(self.world_obj.?, chunk) catch |err| try report(err);
}

/// java: ChunkProviderLoadOrGenerate.populate(LIChunkProvider;II)V
pub fn populate(self: *ChunkProviderLoadOrGenerate, provider: IChunkProvider, x: i32, z: i32) anyerror!void {
    const chunk = try self.provideChunk(self.gpa, x, z);
    if (!chunk.is_terrain_populated) {
        chunk.is_terrain_populated = true;
        if (self.chunk_provider) |generator| {
            try generator.populate(provider, x, z);
            oop.virtual(Chunk, "setChunkModified", chunk, .{});
        }
    }
}

/// java: ChunkProviderLoadOrGenerate.saveChunks(ZLIProgressUpdate;)Z
pub fn saveChunks(self: *ChunkProviderLoadOrGenerate, all: bool, progress: ?IProgressUpdate) error{OutOfMemory}!bool {
    var saved: i32 = 0;
    var total: i32 = 0;
    if (progress != null) {
        for (self.chunks) |slot| {
            if (slot) |chunk| {
                if (oop.virtual(Chunk, "needsSaving", chunk, .{all})) total +%= 1;
            }
        }
    }

    var done: i32 = 0;

    var i: usize = 0;
    while (i < self.chunks.len) : (i += 1) {
        const chunk = self.chunks[i] orelse continue;
        if (all and !chunk.never_save) try self.saveExtraChunkData(chunk);

        if (oop.virtual(Chunk, "needsSaving", chunk, .{all})) {
            try self.saveChunk(chunk);
            chunk.is_modified = false;
            saved +%= 1;
            if (saved == 2 and !all) return false;

            if (progress) |p| {
                done +%= 1;
                if (int.irem(done, 10) == 0) p.setLoadingProgress(int.idiv(done *% 100, total));
            }
        }
    }

    if (all) {
        const loader = self.chunk_loader orelse return true;
        loader.saveExtraData();
    }

    return true;
}

/// java: ChunkProviderLoadOrGenerate.unload100OldestChunks()Z
pub fn unload100OldestChunks(self: *ChunkProviderLoadOrGenerate) anyerror!bool {
    if (self.chunk_loader) |loader| loader.func_814_a();

    return self.chunk_provider.?.unload100OldestChunks();
}

/// java: ChunkProviderLoadOrGenerate.canSave()Z
pub fn canSave(_: *ChunkProviderLoadOrGenerate) bool {
    return true;
}

/// java: ChunkProviderLoadOrGenerate.makeString()Ljava/lang/String;
pub fn makeString(self: *ChunkProviderLoadOrGenerate) []const u8 {
    return std.fmt.bufPrint(&self.string_buffer, "ChunkCache: {d}", .{self.chunks.len}) catch unreachable;
}
