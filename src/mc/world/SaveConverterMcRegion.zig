const std = @import("std");

const java = @import("java");
const oop = java.oop;

const CompressedStreamTools = @import("../misc/CompressedStreamTools.zig");
const IProgressUpdate = @import("../util/IProgressUpdate.zig");
const MathHelper = @import("../util/MathHelper.zig");
const ChunkFile = @import("ChunkFile.zig");
const ChunkFilePattern = @import("ChunkFilePattern.zig");
const ChunkFolderPattern = @import("ChunkFolderPattern.zig");
const ISaveHandler = @import("ISaveHandler.zig");
const RegionFileCache = @import("RegionFileCache.zig");
const SaveFormatComparator = @import("SaveFormatComparator.zig");
const SaveFormatOld = @import("SaveFormatOld.zig");
const SaveHandler = @import("SaveHandler.zig");
const SaveOldDir = @import("SaveOldDir.zig");

const SaveConverterMcRegion = @This();

const flate = std.compress.flate;

// System.out: the server's own log does not have these.
const stdout = std.log.scoped(.stdout);
// Where Java prints the stack trace of an exception and goes on.
const stack_trace = std.log.scoped(.stack_trace);

pub const Base = SaveFormatOld;

base: SaveFormatOld,

/// java: SaveConverterMcRegion.<init>(Ljava/io/File;)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, dir: []const u8) !SaveConverterMcRegion {
    var base: SaveFormatOld = try .init(gpa, io, dir);
    base.kind = .save_converter_mc_region;
    return .{ .base = base };
}

pub fn deinit(self: *SaveConverterMcRegion) void {
    self.base.deinit();
}

/// java: SaveConverterMcRegion.func_22178_a()Ljava/lang/String;
pub fn getFormatName(_: *SaveConverterMcRegion) []const u8 {
    return "Scaevolus' McRegion";
}

// The caller frees the list with `SaveFormatOld.freeSaveList`.
/// java: SaveConverterMcRegion.func_22176_b()Ljava/util/List;
pub fn getSaveList(self: *SaveConverterMcRegion, gpa: std.mem.Allocator) anyerror![]*SaveFormatComparator {
    var heap: std.heap.ArenaAllocator = .init(self.base.gpa);
    defer heap.deinit();
    var list: std.ArrayList(*SaveFormatComparator) = .empty;
    errdefer {
        for (list.items) |save| save.destroy(gpa);
        list.deinit(gpa);
    }
    const files = try SaveFormatOld.listFiles(heap.allocator(), self.base.io, self.base.field_22180_a) orelse return error.NullPointerException;

    for (files) |file| {
        if (SaveFormatOld.isDirectory(self.base.io, file)) {
            const name = std.fs.path.basename(file);
            var found = try self.base.getWorldInfo(name);
            if (found) |*info| {
                defer info.deinit();
                const needs_conversion = info.getSaveVersion() != 19132;
                var display: []const u8 = info.getWorldName();
                if (MathHelper.stringNullOrLengthZero(display)) {
                    display = name;
                }

                try list.ensureUnusedCapacity(gpa, 1);
                list.appendAssumeCapacity(try .init(gpa, name, display, info.getLastTimePlayed(), info.getSizeOnDisk(), needs_conversion));
            }
        }
    }

    return list.toOwnedSlice(gpa);
}

/// java: SaveConverterMcRegion.flushCache()V
pub fn flushCache(self: *SaveConverterMcRegion) void {
    RegionFileCache.func_22192_a(self.base.io);
}

/// java: SaveConverterMcRegion.getSaveLoader(Ljava/lang/String;Z)LISaveHandler;
pub fn getSaveLoader(self: *SaveConverterMcRegion, name: []const u8, create_players: bool) anyerror!ISaveHandler {
    return self.base.newHandler(SaveOldDir, .old_dir, name, create_players);
}

/// java: SaveConverterMcRegion.isOldMapFormat(Ljava/lang/String;)Z
pub fn isOldMapFormat(self: *SaveConverterMcRegion, name: []const u8) anyerror!bool {
    var info = try self.base.getWorldInfo(name) orelse return false;
    defer info.deinit();
    return info.getSaveVersion() == 0;
}

/// java: SaveConverterMcRegion.convertMapFormat(Ljava/lang/String;LIProgressUpdate;)Z
pub fn convertMapFormat(self: *SaveConverterMcRegion, name: []const u8, progress: IProgressUpdate) anyerror!bool {
    progress.setLoadingProgress(0);
    var heap: std.heap.ArenaAllocator = .init(self.base.gpa);
    defer heap.deinit();
    const arena = heap.allocator();
    var chunks: std.ArrayList(ChunkFile) = .empty;
    var folders: std.ArrayList([]const u8) = .empty;
    var nether_chunks: std.ArrayList(ChunkFile) = .empty;
    var nether_folders: std.ArrayList([]const u8) = .empty;
    const world = try std.fs.path.join(arena, &.{ self.base.field_22180_a, name });
    const nether = try std.fs.path.join(arena, &.{ world, "DIM-1" });
    stdout.info("Scanning folders...", .{});
    try self.func_22183_a(arena, world, &chunks, &folders);
    if (SaveFormatOld.exists(self.base.io, nether)) {
        try self.func_22183_a(arena, nether, &nether_chunks, &nether_folders);
    }

    const total: i32 = @intCast(chunks.items.len + nether_chunks.items.len + folders.items.len + nether_folders.items.len);
    stdout.info("Total conversion count is {d}", .{total});
    try self.func_22181_a(world, chunks.items, 0, total, progress);
    try self.func_22181_a(nether, nether_chunks.items, @intCast(chunks.items.len), total, progress);
    var info = try self.base.getWorldInfo(name) orelse return error.NullPointerException;
    defer info.deinit();
    info.setSaveVersion(19132);
    const handler = try oop.virtual(SaveFormatOld, "getSaveLoader", &self.base, .{ name, false });
    try handler.saveWorldInfo(&info);
    try self.func_22182_a(folders.items, @intCast(chunks.items.len + nether_chunks.items.len), total, progress);
    if (SaveFormatOld.exists(self.base.io, nether)) {
        try self.func_22182_a(nether_folders.items, @intCast(chunks.items.len + nether_chunks.items.len + folders.items.len), total, progress);
    }

    return true;
}

// File.listFiles with one of the two filters.
fn listMatching(self: *SaveConverterMcRegion, arena: std.mem.Allocator, path: []const u8, comptime filter: enum { folders, chunks }) ![]const []const u8 {
    const all = try SaveFormatOld.listFiles(arena, self.base.io, path) orelse return error.NullPointerException;
    var matching: std.ArrayList([]const u8) = .empty;
    for (all) |file| {
        const accepted = switch (filter) {
            .folders => ChunkFolderPattern.accept(self.base.io, file),
            .chunks => ChunkFilePattern.accept(path, std.fs.path.basename(file)),
        };
        if (accepted) try matching.append(arena, file);
    }
    return matching.items;
}

/// java: SaveConverterMcRegion.func_22183_a(Ljava/io/File;Ljava/util/ArrayList;Ljava/util/ArrayList;)V
fn func_22183_a(self: *SaveConverterMcRegion, arena: std.mem.Allocator, dir: []const u8, chunks: *std.ArrayList(ChunkFile), folders: *std.ArrayList([]const u8)) !void {
    for (try self.listMatching(arena, dir, .folders)) |folder| {
        try folders.append(arena, folder);

        for (try self.listMatching(arena, folder, .folders)) |inner| {
            for (try self.listMatching(arena, inner, .chunks)) |file| {
                try chunks.append(arena, try .init(file));
            }
        }
    }
}

fn lessThan(_: void, a: ChunkFile, b: ChunkFile) bool {
    return a.compareTo(&b) < 0;
}

fn percentOf(done: i32, total: i32) i32 {
    return java.int.l2i(java.Math.round(100.0 * @as(f64, @floatFromInt(done)) / @as(f64, @floatFromInt(total))));
}

/// java: SaveConverterMcRegion.func_22181_a(Ljava/io/File;Ljava/util/ArrayList;IILIProgressUpdate;)V
fn func_22181_a(self: *SaveConverterMcRegion, dir: []const u8, chunks: []ChunkFile, done_before: i32, total: i32, progress: IProgressUpdate) !void {
    const gpa = self.base.gpa;
    const io = self.base.io;
    var done = done_before;
    std.mem.sort(ChunkFile, chunks, {}, lessThan);

    for (chunks) |*chunk| {
        const x = chunk.func_22323_b();
        const z = chunk.func_22321_c();
        const region = try RegionFileCache.func_22193_a(gpa, io, dir, x, z);
        if (!region.func_22202_c(x & 31, z & 31)) {
            copy: {
                // A GZIPInputStream that fails anywhere leaves the chunk unwritten.
                const data = readGzipped(gpa, io, chunk.func_22324_a()) catch |e| switch (e) {
                    error.OutOfMemory => return error.OutOfMemory,
                    else => {
                        stack_trace.warn("{s}: {s}", .{ chunk.func_22324_a(), @errorName(e) });
                        break :copy;
                    },
                };
                defer gpa.free(data);
                const out = (try region.getChunkDataOutputStream(x & 31, z & 31)).?;
                defer out.destroy();
                out.writer().writeAll(data) catch return error.OutOfMemory;
                out.close() catch |e| switch (e) {
                    error.OutOfMemory => return error.OutOfMemory,
                    else => stack_trace.warn("{s}: {s}", .{ chunk.func_22324_a(), @errorName(e) }),
                };
            }
        }

        done +%= 1;
        progress.setLoadingProgress(percentOf(done, total));
    }

    RegionFileCache.func_22192_a(io);
}

// Everything a GZIPInputStream over the file reads, further members included.
fn readGzipped(gpa: std.mem.Allocator, io: std.Io, path: []const u8) ![]u8 {
    const file = try std.Io.Dir.cwd().readFileAlloc(io, path, gpa, .unlimited);
    defer gpa.free(file);
    var in: std.Io.Reader = .fixed(file);
    try CompressedStreamTools.readGzipHeader(&in);
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    var window: [flate.max_window_len]u8 = undefined;
    while (true) {
        const start = out.written().len;
        var gzip: flate.Decompress = .init(&in, .raw, &window);
        _ = gzip.reader.streamRemaining(&out.writer) catch |e| switch (e) {
            error.WriteFailed => return error.OutOfMemory,
            else => return error.IOException,
        };
        const member = out.written()[start..];
        const rest = in.bufferedLen();
        const crc = try in.takeInt(u32, .little);
        const size = try in.takeInt(u32, .little);
        if (crc != std.hash.Crc32.hash(member) or size != @as(u32, @truncate(member.len))) return error.IOException;
        if (rest <= 26) break;
        CompressedStreamTools.readGzipHeader(&in) catch break;
    }
    return out.toOwnedSlice();
}

/// java: SaveConverterMcRegion.func_22182_a(Ljava/util/ArrayList;IILIProgressUpdate;)V
fn func_22182_a(self: *SaveConverterMcRegion, folders: []const []const u8, done_before: i32, total: i32, progress: IProgressUpdate) !void {
    var heap: std.heap.ArenaAllocator = .init(self.base.gpa);
    defer heap.deinit();
    var done = done_before;

    for (folders) |folder| {
        const files = try SaveFormatOld.listFiles(heap.allocator(), self.base.io, folder) orelse return error.NullPointerException;
        try SaveFormatOld.func_22179_a(heap.allocator(), self.base.io, files);
        SaveHandler.delete(self.base.io, folder);
        done +%= 1;
        progress.setLoadingProgress(percentOf(done, total));
    }
}
