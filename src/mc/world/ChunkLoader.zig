const std = @import("std");

const java = @import("java");
const oop = java.oop;

const TileEntity = @import("../block/TileEntity.zig");
const Entity = @import("../entity/Entity.zig");
const EntityList = @import("../entity/EntityList.zig");
const CompressedStreamTools = @import("../misc/CompressedStreamTools.zig");
const NBTBase = @import("../nbt/NBTBase.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const NBTTagList = @import("../nbt/NBTTagList.zig");
const ChunkPosition = @import("../util/ChunkPosition.zig");
const NibbleArray = @import("../util/NibbleArray.zig");
const Chunk = @import("Chunk.zig");
const World = @import("World.zig");

const ChunkLoader = @This();

// Java's System.out and printStackTrace.
const stdout = std.log.scoped(.stdout);
const stack_trace = std.log.scoped(.stack_trace);

gpa: std.mem.Allocator,
io: std.Io,
// Borrowed.
save_dir: []const u8,
create_if_necessary: bool,

/// java: ChunkLoader.<init>(Ljava/io/File;Z)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, save_dir: []const u8, create_if_necessary: bool) ChunkLoader {
    return .{ .gpa = gpa, .io = io, .save_dir = save_dir, .create_if_necessary = create_if_necessary };
}

// Integer.toString(value, 36)
fn toString36(buf: *[7]u8, value: i32) []const u8 {
    var rest: u32 = @abs(value);
    var i: usize = buf.len;
    while (true) {
        i -= 1;
        buf[i] = "0123456789abcdefghijklmnopqrstuvwxyz"[rest % 36];
        rest /= 36;
        if (rest == 0) break;
    }
    if (value < 0) {
        i -= 1;
        buf[i] = '-';
    }
    return buf[i..];
}

fn exists(self: *const ChunkLoader, path: []const u8) bool {
    std.Io.Dir.cwd().access(self.io, path, .{}) catch return false;
    return true;
}

fn length(self: *const ChunkLoader, path: []const u8) i64 {
    const stat = std.Io.Dir.cwd().statFile(self.io, path, .{}) catch return 0;
    return @intCast(stat.size);
}

// The caller frees the path.
/// java: ChunkLoader.chunkFileForXZ(II)Ljava/io/File;
pub fn chunkFileForXZ(self: *ChunkLoader, x: i32, z: i32) std.mem.Allocator.Error!?[]u8 {
    const gpa = self.gpa;
    var x_buf: [7]u8 = undefined;
    var z_buf: [7]u8 = undefined;
    var name_buf: [32]u8 = undefined;
    const name = std.fmt.bufPrint(&name_buf, "c.{s}.{s}.dat", .{ toString36(&x_buf, x), toString36(&z_buf, z) }) catch unreachable;
    const x_dir = try std.fs.path.join(gpa, &.{ self.save_dir, toString36(&x_buf, x & 63) });
    defer gpa.free(x_dir);
    if (!self.exists(x_dir)) {
        if (!self.create_if_necessary) return null;

        std.Io.Dir.cwd().createDir(self.io, x_dir, .default_dir) catch {};
    }

    const z_dir = try std.fs.path.join(gpa, &.{ x_dir, toString36(&z_buf, z & 63) });
    defer gpa.free(z_dir);
    if (!self.exists(z_dir)) {
        if (!self.create_if_necessary) return null;

        std.Io.Dir.cwd().createDir(self.io, z_dir, .default_dir) catch {};
    }

    const file = try std.fs.path.join(gpa, &.{ z_dir, name });
    if (!self.exists(file) and !self.create_if_necessary) {
        gpa.free(file);
        return null;
    }
    return file;
}

/// java: ChunkLoader.loadChunk(LWorld;II)LChunk;
pub fn loadChunk(self: *ChunkLoader, gpa: std.mem.Allocator, world: *World, x: i32, z: i32) !?*Chunk {
    const path = (try self.chunkFileForXZ(x, z)) orelse return null;
    defer self.gpa.free(path);
    if (self.exists(path)) {
        return self.readChunk(gpa, world, path, x, z) catch |e| switch (e) {
            error.OutOfMemory => return error.OutOfMemory,
            else => {
                stack_trace.warn("{t}", .{e});
                return null;
            },
        };
    }

    return null;
}

// The body of the `try` in loadChunk.
fn readChunk(self: *ChunkLoader, gpa: std.mem.Allocator, world: *World, path: []const u8, x: i32, z: i32) !?*Chunk {
    const file = try std.Io.Dir.cwd().openFile(self.io, path, .{});
    defer file.close(self.io);
    var buffer: [4096]u8 = undefined;
    var reader = file.reader(self.io, &buffer);
    const root = try CompressedStreamTools.func_1138_a(gpa, &reader.interface);
    defer root.destroy();
    if (!root.hasKey("Level")) {
        stdout.info("Chunk file at {d},{d} is missing level data, skipping", .{ x, z });
        return null;
    }

    try checkType(root, "Level", .compound);
    const level = try root.getCompoundTag("Level");
    if (!level.hasKey("Blocks")) {
        stdout.info("Chunk file at {d},{d} is missing block data, skipping", .{ x, z });
        return null;
    }

    var chunk = try loadChunkIntoWorldFromCompound(gpa, world, level);
    errdefer discard(chunk);
    if (!chunk.isAtLocation(x, z)) {
        stdout.info("Chunk file at {d},{d} is in the wrong location; relocating. (Expected {d}, {d}, got {d}, {d})", .{ x, z, x, z, chunk.x_position, chunk.z_position });
        // b1.7.3 sets these beside "Level", not in it, so the reload finds the same position.
        try root.setInteger("xPos", x);
        try root.setInteger("zPos", z);
        const reloaded = try loadChunkIntoWorldFromCompound(gpa, world, level);
        discard(chunk);
        chunk = reloaded;
    }

    chunk.removeUnknownBlocks();
    return chunk;
}

// Stands in for the garbage collector: a chunk that never reached the world.
pub fn discard(chunk: *Chunk) void {
    var it = chunk.chunk_tile_entity_map.iterator();
    while (it.next()) |node| node.value.destroy(chunk.gpa);
    chunk.deinit();
}

// Java's cast of a tag of another class throws, where the Zig getters would panic.
pub fn checkType(tag: *const NBTTagCompound, key: []const u8, kind: NBTBase.Kind) error{ClassCast}!void {
    for (tag.values()) |entry| {
        if (std.mem.eql(u8, entry.key, key) and entry.tag.kind != kind) return error.ClassCast;
    }
}

fn elementAt(list: *const NBTTagList, index: i32) error{ClassCast}!*NBTTagCompound {
    const tag = list.tagAt(index);
    if (tag.kind != .compound) return error.ClassCast;
    return oop.cast(NBTTagCompound, tag);
}

/// java: ChunkLoader.saveChunk(LWorld;LChunk;)V
pub fn saveChunk(self: *ChunkLoader, world: *World, chunk: *Chunk) !void {
    try world.checkSessionLock();
    const path = (try self.chunkFileForXZ(chunk.x_position, chunk.z_position)) orelse return error.NullPointerException;
    defer self.gpa.free(path);
    if (self.exists(path)) {
        const info = world.worldInfo();
        info.setSizeOnDisk(info.getSizeOnDisk() -% self.length(path));
    }

    self.writeChunk(world, chunk, path) catch |e| switch (e) {
        error.OutOfMemory => return error.OutOfMemory,
        else => stack_trace.warn("{t}", .{e}),
    };
}

// The body of the `try` in saveChunk.
fn writeChunk(self: *ChunkLoader, world: *World, chunk: *Chunk, path: []const u8) !void {
    const gpa = self.gpa;
    const cwd = std.Io.Dir.cwd();
    const tmp = try std.fs.path.join(gpa, &.{ self.save_dir, "tmp_chunk.dat" });
    defer gpa.free(tmp);
    {
        const file = try cwd.createFile(self.io, tmp, .{});
        defer file.close(self.io);
        var buffer: [4096]u8 = undefined;
        var writer = file.writer(self.io, &buffer);
        const root = try NBTTagCompound.init(gpa);
        defer root.destroy();
        const level = try NBTTagCompound.init(gpa);
        {
            errdefer level.destroy();
            try root.setCompoundTag("Level", level);
        }
        try storeChunkInCompound(chunk, world, level);
        try CompressedStreamTools.writeGzippedCompoundToOutputStream(root, &writer.interface);
        try writer.interface.flush();
    }
    if (self.exists(path)) {
        cwd.deleteFile(self.io, path) catch cwd.deleteDir(self.io, path) catch {};
    }

    cwd.rename(tmp, cwd, path, self.io) catch {};
    const info = world.worldInfo();
    info.setSizeOnDisk(info.getSizeOnDisk() +% self.length(path));
}

// The tag borrows the chunk's arrays, as in Java.
/// java: ChunkLoader.storeChunkInCompound(LChunk;LWorld;LNBTTagCompound;)V
pub fn storeChunkInCompound(chunk: *Chunk, world: *World, tag: *NBTTagCompound) !void {
    const gpa = tag.base.gpa;
    try world.checkSessionLock();
    try tag.setInteger("xPos", chunk.x_position);
    try tag.setInteger("zPos", chunk.z_position);
    try tag.setLong("LastUpdate", world.getWorldTime());
    try tag.setByteArray("Blocks", chunk.blocks);
    try tag.setByteArray("Data", chunk.data.data);
    try tag.setByteArray("SkyLight", chunk.skylight_map.data);
    try tag.setByteArray("BlockLight", chunk.blocklight_map.data);
    try tag.setByteArray("HeightMap", chunk.height_map);
    try tag.setBoolean("TerrainPopulated", chunk.is_terrain_populated);
    chunk.has_entities = false;
    const entities = try NBTTagList.init(gpa);
    {
        errdefer entities.destroy();
        var i: usize = 0;
        while (i < chunk.entities.len) : (i += 1) {
            for (chunk.entities[i].items) |entity| {
                chunk.has_entities = true;
                const entry = try NBTTagCompound.init(gpa);
                errdefer entry.destroy();
                if (entity.addEntityID(entry)) {
                    try entities.setTag(&entry.base);
                } else {
                    entry.destroy();
                }
            }
        }

        try tag.setTag("Entities", &entities.base);
    }
    const tiles = try NBTTagList.init(gpa);
    errdefer tiles.destroy();
    var it = chunk.chunk_tile_entity_map.iterator();
    while (it.next()) |node| {
        const entry = try NBTTagCompound.init(gpa);
        errdefer entry.destroy();
        oop.virtual(TileEntity, "writeToNBT", node.value, .{entry});
        try tiles.setTag(&entry.base);
    }

    try tag.setTag("TileEntities", &tiles.base);
}

// The chunk copies the arrays: in Java it shares them with a tag that is dropped afterwards.
/// java: ChunkLoader.loadChunkIntoWorldFromCompound(LWorld;LNBTTagCompound;)LChunk;
pub fn loadChunkIntoWorldFromCompound(gpa: std.mem.Allocator, world: *World, tag: *NBTTagCompound) !*Chunk {
    try checkType(tag, "xPos", .int);
    const x = tag.getInteger("xPos");
    try checkType(tag, "zPos", .int);
    const z = tag.getInteger("zPos");
    const chunk = try Chunk.init(gpa, world, x, z);
    errdefer discard(chunk);
    try checkType(tag, "Blocks", .byte_array);
    chunk.blocks = try gpa.dupe(i8, tag.getByteArray("Blocks"));
    try checkType(tag, "Data", .byte_array);
    chunk.data = .initBytes(try gpa.dupe(i8, tag.getByteArray("Data")));
    try checkType(tag, "SkyLight", .byte_array);
    chunk.skylight_map = .initBytes(try gpa.dupe(i8, tag.getByteArray("SkyLight")));
    try checkType(tag, "BlockLight", .byte_array);
    chunk.blocklight_map = .initBytes(try gpa.dupe(i8, tag.getByteArray("BlockLight")));
    try checkType(tag, "HeightMap", .byte_array);
    const height_map = try gpa.dupe(i8, tag.getByteArray("HeightMap"));
    gpa.free(chunk.height_map);
    chunk.height_map = height_map;
    try checkType(tag, "TerrainPopulated", .byte);
    chunk.is_terrain_populated = tag.getBoolean("TerrainPopulated");
    if (!chunk.data.isValid()) {
        try resetNibbles(gpa, &chunk.data, chunk.blocks.len);
    }

    // A missing HeightMap is an empty array, never null.
    if (!chunk.skylight_map.isValid()) {
        const fresh = try gpa.alloc(i8, 256);
        @memset(fresh, 0);
        gpa.free(chunk.height_map);
        chunk.height_map = fresh;
        try resetNibbles(gpa, &chunk.skylight_map, chunk.blocks.len);
        chunk.generateSkylightMap();
    }

    if (!chunk.blocklight_map.isValid()) {
        try resetNibbles(gpa, &chunk.blocklight_map, chunk.blocks.len);
        chunk.func_1014_a();
    }

    try checkType(tag, "Entities", .list);
    const entities = try tag.getTagList("Entities");
    var i: i32 = 0;
    while (i < entities.tagCount()) : (i += 1) {
        const entry = try elementAt(entities, i);
        const entity = EntityList.createEntityFromNBT(entry, world);
        chunk.has_entities = true;
        if (entity != null) {
            try chunk.addEntity(entity.?);
        }
    }

    try checkType(tag, "TileEntities", .list);
    const tiles = try tag.getTagList("TileEntities");
    var j: i32 = 0;
    while (j < tiles.tagCount()) : (j += 1) {
        const entry = try elementAt(tiles, j);
        if (TileEntity.createAndLoadEntity(gpa, entry)) |tile| {
            try addTileEntity(chunk, tile);
        }
    }

    return chunk;
}

fn resetNibbles(gpa: std.mem.Allocator, nibbles: *NibbleArray, size: usize) !void {
    const fresh: NibbleArray = try .init(gpa, @intCast(size));
    nibbles.deinit(gpa);
    nibbles.* = fresh;
}

fn addTileEntity(chunk: *Chunk, tile: *TileEntity) !void {
    errdefer tile.destroy(chunk.gpa);
    // Java's array access throws for a position outside the blocks, and loadChunk catches it.
    const x = tile.x_coord -% chunk.x_position *% 16;
    const z = tile.z_coord -% chunk.z_position *% 16;
    const index = java.int.ishl(x, 11) | java.int.ishl(z, 7) | tile.y_coord;
    if (index < 0 or index >= chunk.blocks.len) return error.ArrayIndexOutOfBounds;
    try chunk.addTileEntity(tile);
    const position: ChunkPosition = .init(tile.x_coord -% chunk.x_position *% 16, tile.y_coord, tile.z_coord -% chunk.z_position *% 16);
    // The chunk refuses a tile entity whose block holds none.
    if (chunk.chunk_tile_entity_map.get(position) != tile) tile.destroy(chunk.gpa);
}

/// java: ChunkLoader.func_814_a()V
pub fn func_814_a(_: *ChunkLoader) void {}

/// java: ChunkLoader.saveExtraData()V
pub fn saveExtraData(_: *ChunkLoader) void {}

/// java: ChunkLoader.saveExtraChunkData(LWorld;LChunk;)V
pub fn saveExtraChunkData(_: *ChunkLoader, _: *World, _: *Chunk) !void {}
