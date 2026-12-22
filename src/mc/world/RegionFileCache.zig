const std = @import("std");

const RegionFile = @import("RegionFile.zig");

const RegionFileCache = @This();

// Keys are the paths, which each entry's RegionFile owns. Soft references are never cleared here.
/// java: RegionFileCache.<clinit>()V
var cache: std.StringHashMapUnmanaged(*RegionFile) = .empty;
var cache_gpa: std.mem.Allocator = undefined;
var mutex: std.Io.Mutex = .init;

// The result is the cache's: it lasts until the cache is cleared.
/// java: RegionFileCache.func_22193_a(Ljava/io/File;II)LRegionFile;
pub fn func_22193_a(gpa: std.mem.Allocator, io: std.Io, world_dir: []const u8, x: i32, z: i32) !*RegionFile {
    mutex.lockUncancelable(io);
    defer mutex.unlock(io);
    const region_dir = try std.fs.path.join(gpa, &.{ world_dir, "region" });
    defer gpa.free(region_dir);
    var name_buf: [32]u8 = undefined;
    const name = std.fmt.bufPrint(&name_buf, "r.{d}.{d}.mcr", .{ x >> 5, z >> 5 }) catch unreachable;
    const path = try std.fs.path.join(gpa, &.{ region_dir, name });
    defer gpa.free(path);
    if (cache.get(path)) |region| return region;

    const cwd = std.Io.Dir.cwd();
    cwd.access(io, region_dir, .{}) catch cwd.createDirPath(io, region_dir) catch {};

    if (cache.count() >= 256) clear();

    const region = try RegionFile.init(gpa, io, path);
    errdefer region.release();
    if (cache.count() == 0) cache_gpa = gpa;
    try cache.put(cache_gpa, region.file_name, region);
    return region;
}

/// java: RegionFileCache.func_22192_a()V
pub fn func_22192_a(io: std.Io) void {
    mutex.lockUncancelable(io);
    defer mutex.unlock(io);
    clear();
}

fn clear() void {
    if (cache.count() == 0) return;
    var it = cache.valueIterator();
    while (it.next()) |region| {
        region.*.func_22196_b();
        region.*.release();
    }
    cache.deinit(cache_gpa);
    cache = .empty;
}

/// java: RegionFileCache.getSizeDelta(Ljava/io/File;II)I
pub fn getSizeDelta(gpa: std.mem.Allocator, io: std.Io, world_dir: []const u8, x: i32, z: i32) !i32 {
    const region = try func_22193_a(gpa, io, world_dir, x, z);
    return region.func_22209_a();
}

/// java: RegionFileCache.getChunkInputStream(Ljava/io/File;II)Ljava/io/DataInputStream;
pub fn getChunkInputStream(gpa: std.mem.Allocator, io: std.Io, world_dir: []const u8, x: i32, z: i32) !?*RegionFile.DataInput {
    const region = try func_22193_a(gpa, io, world_dir, x, z);
    return region.getChunkDataInputStream(x & 31, z & 31);
}

/// java: RegionFileCache.getChunkOutputStream(Ljava/io/File;II)Ljava/io/DataOutputStream;
pub fn getChunkOutputStream(gpa: std.mem.Allocator, io: std.Io, world_dir: []const u8, x: i32, z: i32) !?*RegionFile.DataOutput {
    const region = try func_22193_a(gpa, io, world_dir, x, z);
    return region.getChunkDataOutputStream(x & 31, z & 31);
}
