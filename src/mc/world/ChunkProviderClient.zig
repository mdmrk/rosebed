const std = @import("std");

const java = @import("java");
const oop = java.oop;

const ChunkCoordIntPair = @import("../util/ChunkCoordIntPair.zig");
const IProgressUpdate = @import("../util/IProgressUpdate.zig");
const Chunk = @import("Chunk.zig");
const ChunkMap = @import("ChunkMap.zig").ChunkMap;
const EmptyChunk = @import("EmptyChunk.zig");
const IChunkProvider = @import("IChunkProvider.zig");
const World = @import("World.zig");

const ChunkProviderClient = @This();

const Context = struct {
    pub fn hashCode(k: ChunkCoordIntPair) i32 {
        return k.hashCode();
    }
    pub fn equals(a: ChunkCoordIntPair, b: ChunkCoordIntPair) bool {
        return a.equals(b);
    }
};

gpa: std.mem.Allocator,
blank_chunk: *Chunk,
chunk_mapping: ChunkMap(ChunkCoordIntPair, Context) = .empty,
field_889_c: std.ArrayList(*Chunk) = .empty,
world_obj: *World,
string_buffer: [48]u8 = undefined,

/// java: ChunkProviderClient.<init>(LWorld;)V
pub fn init(gpa: std.mem.Allocator, world: *World) !ChunkProviderClient {
    const blocks = try gpa.alloc(i8, 32768);
    errdefer gpa.free(blocks);
    @memset(blocks, 0);
    const blank = try EmptyChunk.initBlocks(gpa, world, blocks, 0, 0);
    return .{ .gpa = gpa, .blank_chunk = &blank.base, .world_obj = world };
}

pub fn deinit(self: *ChunkProviderClient) void {
    var it = self.chunk_mapping.iterator();
    while (it.next()) |node| node.value.deinit();
    self.chunk_mapping.deinit(self.gpa);
    self.field_889_c.deinit(self.gpa);
    self.blank_chunk.deinit();
}

pub fn iface(self: *ChunkProviderClient) IChunkProvider {
    return .from(ChunkProviderClient, self);
}

/// java: ChunkProviderClient.chunkExists(II)Z
pub inline fn chunkExists(_: *ChunkProviderClient, _: i32, _: i32) bool {
    return true;
}

/// java: ChunkProviderClient.func_539_c(II)V
pub fn func_539_c(self: *ChunkProviderClient, x: i32, z: i32) anyerror!void {
    const var3 = try self.provideChunk(self.gpa, x, z);
    if (!oop.virtual(Chunk, "isEmpty", var3, .{})) {
        oop.virtual(Chunk, "onChunkUnload", var3, .{});
    }

    const removed = self.chunk_mapping.remove(self.gpa, .init(x, z));
    for (self.field_889_c.items, 0..) |chunk, i| {
        if (chunk == var3) {
            _ = self.field_889_c.orderedRemove(i);
            break;
        }
    }
    if (removed != null) var3.deinit();
}

/// java: ChunkProviderClient.prepareChunk(II)LChunk;
pub fn prepareChunk(self: *ChunkProviderClient, _: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
    const var3: ChunkCoordIntPair = .init(x, z);
    const var4 = try self.gpa.alloc(i8, 32768);
    @memset(var4, 0);
    const var5 = Chunk.initBlocks(self.gpa, self.world_obj, var4, x, z) catch |err| {
        self.gpa.free(var4);
        return err;
    };
    errdefer var5.deinit();
    @memset(var5.skylight_map.data, -1);
    const replaced = try self.chunk_mapping.put(self.gpa, var3, var5);
    if (replaced) |old| old.deinit();
    var5.is_chunk_loaded = true;
    return var5;
}

pub inline fn loadedChunk(self: *ChunkProviderClient, x: i32, z: i32) ?*Chunk {
    return self.chunk_mapping.get(.init(x, z));
}

/// java: ChunkProviderClient.provideChunk(II)LChunk;
pub fn provideChunk(self: *ChunkProviderClient, _: std.mem.Allocator, x: i32, z: i32) anyerror!*Chunk {
    return self.chunk_mapping.get(.init(x, z)) orelse self.blank_chunk;
}

/// java: ChunkProviderClient.saveChunks(ZLIProgressUpdate;)Z
pub fn saveChunks(_: *ChunkProviderClient, _: bool, _: ?IProgressUpdate) anyerror!bool {
    return true;
}

/// java: ChunkProviderClient.unload100OldestChunks()Z
pub fn unload100OldestChunks(_: *ChunkProviderClient) anyerror!bool {
    return false;
}

/// java: ChunkProviderClient.canSave()Z
pub fn canSave(_: *ChunkProviderClient) bool {
    return false;
}

/// java: ChunkProviderClient.populate(LIChunkProvider;II)V
pub fn populate(_: *ChunkProviderClient, _: IChunkProvider, _: i32, _: i32) anyerror!void {}

/// java: ChunkProviderClient.makeString()Ljava/lang/String;
pub fn makeString(self: *ChunkProviderClient) []const u8 {
    return std.fmt.bufPrint(&self.string_buffer, "MultiplayerChunkCache: {d}", .{self.chunk_mapping.count()}) catch unreachable;
}
