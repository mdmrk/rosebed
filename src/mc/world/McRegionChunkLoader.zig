const std = @import("std");

const CompressedStreamTools = @import("../misc/CompressedStreamTools.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const Chunk = @import("Chunk.zig");
const ChunkLoader = @import("ChunkLoader.zig");
const RegionFileCache = @import("RegionFileCache.zig");
const World = @import("World.zig");

const McRegionChunkLoader = @This();

// Java's System.out and printStackTrace.
const stdout = std.log.scoped(.stdout);
const stack_trace = std.log.scoped(.stack_trace);

gpa: std.mem.Allocator,
io: std.Io,
// Borrowed.
world_dir: []const u8,

/// java: McRegionChunkLoader.<init>(Ljava/io/File;)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, world_dir: []const u8) McRegionChunkLoader {
    return .{ .gpa = gpa, .io = io, .world_dir = world_dir };
}

/// java: McRegionChunkLoader.loadChunk(LWorld;II)LChunk;
pub fn loadChunk(self: *McRegionChunkLoader, gpa: std.mem.Allocator, world: *World, x: i32, z: i32) !?*Chunk {
    const in = (try RegionFileCache.getChunkInputStream(self.gpa, self.io, self.world_dir, x, z)) orelse return null;
    defer in.destroy();
    const root = try CompressedStreamTools.func_1141_a(gpa, in.reader());
    defer root.destroy();
    if (!root.hasKey("Level")) {
        stdout.info("Chunk file at {d},{d} is missing level data, skipping", .{ x, z });
        return null;
    }

    try ChunkLoader.checkType(root, "Level", .compound);
    const level = try root.getCompoundTag("Level");
    if (!level.hasKey("Blocks")) {
        stdout.info("Chunk file at {d},{d} is missing block data, skipping", .{ x, z });
        return null;
    }

    var chunk = try ChunkLoader.loadChunkIntoWorldFromCompound(gpa, world, level);
    errdefer ChunkLoader.discard(chunk);
    if (!chunk.isAtLocation(x, z)) {
        stdout.info("Chunk file at {d},{d} is in the wrong location; relocating. (Expected {d}, {d}, got {d}, {d})", .{ x, z, x, z, chunk.x_position, chunk.z_position });
        // b1.7.3 sets these beside "Level", not in it, so the reload finds the same position.
        try root.setInteger("xPos", x);
        try root.setInteger("zPos", z);
        const reloaded = try ChunkLoader.loadChunkIntoWorldFromCompound(gpa, world, level);
        ChunkLoader.discard(chunk);
        chunk = reloaded;
    }

    chunk.removeUnknownBlocks();
    return chunk;
}

/// java: McRegionChunkLoader.saveChunk(LWorld;LChunk;)V
pub fn saveChunk(self: *McRegionChunkLoader, world: *World, chunk: *Chunk) !void {
    try world.checkSessionLock();

    self.writeChunk(world, chunk) catch |e| switch (e) {
        error.OutOfMemory, error.WriteFailed => return error.OutOfMemory,
        else => stack_trace.warn("{t}", .{e}),
    };
}

// The body of the `try` in saveChunk.
fn writeChunk(self: *McRegionChunkLoader, world: *World, chunk: *Chunk) !void {
    const gpa = self.gpa;
    const out = (try RegionFileCache.getChunkOutputStream(gpa, self.io, self.world_dir, chunk.x_position, chunk.z_position)) orelse return error.NullPointerException;
    defer out.destroy();
    const root = try NBTTagCompound.init(gpa);
    defer root.destroy();
    const level = try NBTTagCompound.init(gpa);
    {
        errdefer level.destroy();
        try root.setCompoundTag("Level", level);
    }
    try ChunkLoader.storeChunkInCompound(chunk, world, level);
    try CompressedStreamTools.func_1139_a(root, out.writer());
    try out.close();
    const info = world.worldInfo();
    const delta = try RegionFileCache.getSizeDelta(gpa, self.io, self.world_dir, chunk.x_position, chunk.z_position);
    info.setSizeOnDisk(info.getSizeOnDisk() +% delta);
}

/// java: McRegionChunkLoader.saveExtraChunkData(LWorld;LChunk;)V
pub fn saveExtraChunkData(_: *McRegionChunkLoader, _: *World, _: *Chunk) !void {}

/// java: McRegionChunkLoader.func_814_a()V
pub fn func_814_a(_: *McRegionChunkLoader) void {}

/// java: McRegionChunkLoader.saveExtraData()V
pub fn saveExtraData(_: *McRegionChunkLoader) void {}
