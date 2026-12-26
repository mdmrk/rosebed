const std = @import("std");

const java = @import("java");

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const CompressedStreamTools = @import("../misc/CompressedStreamTools.zig");
const NBTBase = @import("../nbt/NBTBase.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const ChunkLoader = @import("ChunkLoader.zig");
const IChunkLoader = @import("IChunkLoader.zig");
const IPlayerFileData = @import("IPlayerFileData.zig");
const McRegionChunkLoader = @import("McRegionChunkLoader.zig");
const PlayerNBTManager = @import("PlayerNBTManager.zig");
const SaveOldDir = @import("SaveOldDir.zig");
const WorldInfo = @import("WorldInfo.zig");
const WorldProvider = @import("WorldProvider.zig");
const WorldProviderHell = @import("WorldProviderHell.zig");

const SaveHandler = @This();

// Where Java prints the stack trace of an exception and goes on.
const stack_trace = std.log.scoped(.stack_trace);

pub const Kind = enum {
    save_handler,
    player_nbt_manager,
    save_old_dir,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .save_handler => SaveHandler,
            .player_nbt_manager => PlayerNBTManager,
            .save_old_dir => SaveOldDir,
        };
    }
};

// Java leaves the loaders it hands out to the garbage collector; here the handler owns them.
const Loader = struct {
    ptr: union(enum) { chunk: *ChunkLoader, region: *McRegionChunkLoader },
    dir: ?[]u8,
};

kind: Kind = .save_handler,
gpa: std.mem.Allocator,
io: std.Io,
save_directory: []u8,
players_directory: []u8,
data_directory: []u8,
now: i64,
loaders: std.ArrayList(Loader) = .empty,

/// java: SaveHandler.<init>(Ljava/io/File;Ljava/lang/String;Z)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, saves_dir: []const u8, name: []const u8, create_players: bool) !SaveHandler {
    const now: i64 = @intCast(@divFloor(std.Io.Clock.now(.real, io).nanoseconds, std.time.ns_per_ms));
    const save_directory = try std.fs.path.join(gpa, &.{ saves_dir, name });
    errdefer gpa.free(save_directory);
    mkdirs(io, save_directory);
    const players_directory = try std.fs.path.join(gpa, &.{ save_directory, "players" });
    errdefer gpa.free(players_directory);
    const data_directory = try std.fs.path.join(gpa, &.{ save_directory, "data" });
    errdefer gpa.free(data_directory);
    mkdirs(io, data_directory);
    if (create_players) mkdirs(io, players_directory);

    var self: SaveHandler = .{ .gpa = gpa, .io = io, .save_directory = save_directory, .players_directory = players_directory, .data_directory = data_directory, .now = now };
    try self.setSessionLock();
    return self;
}

pub fn deinit(self: *SaveHandler) void {
    for (self.loaders.items) |loader| {
        switch (loader.ptr) {
            inline else => |p| self.gpa.destroy(p),
        }
        if (loader.dir) |dir| self.gpa.free(dir);
    }
    self.loaders.deinit(self.gpa);
    self.gpa.free(self.save_directory);
    self.gpa.free(self.players_directory);
    self.gpa.free(self.data_directory);
}

fn mkdirs(io: std.Io, path: []const u8) void {
    std.Io.Dir.cwd().createDirPath(io, path) catch {};
}

fn exists(self: *const SaveHandler, path: []const u8) bool {
    std.Io.Dir.cwd().access(self.io, path, .{}) catch return false;
    return true;
}

// File.delete: a file or an empty directory.
pub fn delete(io: std.Io, path: []const u8) void {
    const cwd = std.Io.Dir.cwd();
    cwd.deleteFile(io, path) catch cwd.deleteDir(io, path) catch {};
}

// File.renameTo
pub fn renameTo(io: std.Io, from: []const u8, to: []const u8) void {
    const cwd = std.Io.Dir.cwd();
    cwd.rename(from, cwd, to, io) catch {};
}

/// java: SaveHandler.func_22154_d()V
/// java: PlayerNBTManager.func_22098_f()V
fn setSessionLock(self: *SaveHandler) !void {
    const path = try std.fs.path.join(self.gpa, &.{ self.save_directory, "session.lock" });
    defer self.gpa.free(path);
    var bytes: [8]u8 = undefined;
    std.mem.writeInt(i64, &bytes, self.now, .big);
    std.Io.Dir.cwd().writeFile(self.io, .{ .sub_path = path, .data = &bytes }) catch |e| {
        stack_trace.warn("{s}", .{@errorName(e)});
        // A plain RuntimeException: the game breaks, it does not warn of a conflict.
        return error.SessionLockNotWritten;
    };
}

/// java: SaveHandler.getSaveDirectory()Ljava/io/File;
pub fn getSaveDirectory(self: *SaveHandler) []const u8 {
    return self.save_directory;
}

// Both errors are Java's MinecraftException, with its two messages.
/// java: SaveHandler.func_22150_b()V
pub fn checkSessionLock(self: *SaveHandler) anyerror!void {
    const path = try std.fs.path.join(self.gpa, &.{ self.save_directory, "session.lock" });
    defer self.gpa.free(path);
    var buffer: [8]u8 = undefined;
    const bytes = std.Io.Dir.cwd().readFile(self.io, path, &buffer) catch return error.SessionLockFailed;
    if (bytes.len < 8) return error.SessionLockFailed;
    if (std.mem.readInt(i64, &buffer, .big) != self.now) return error.SaveAccessedElsewhere;
}

/// java: SaveHandler.getChunkLoader(LWorldProvider;)LIChunkLoader;
pub fn getChunkLoader(self: *SaveHandler, provider: *WorldProvider) anyerror!IChunkLoader {
    if (java.oop.instanceOf(WorldProviderHell, provider)) {
        const dir = try std.fs.path.join(self.gpa, &.{ self.save_directory, "DIM-1" });
        errdefer self.gpa.free(dir);
        mkdirs(self.io, dir);
        return self.newChunkLoader(dir, dir);
    } else {
        return self.newChunkLoader(self.save_directory, null);
    }
}

fn newChunkLoader(self: *SaveHandler, dir: []const u8, owned: ?[]u8) !IChunkLoader {
    try self.loaders.ensureUnusedCapacity(self.gpa, 1);
    const loader = try self.gpa.create(ChunkLoader);
    loader.* = .init(self.gpa, self.io, dir, true);
    self.loaders.appendAssumeCapacity(.{ .ptr = .{ .chunk = loader }, .dir = owned });
    return .from(ChunkLoader, loader);
}

pub fn newRegionLoader(self: *SaveHandler, dir: []const u8, owned: ?[]u8) !IChunkLoader {
    try self.loaders.ensureUnusedCapacity(self.gpa, 1);
    const loader = try self.gpa.create(McRegionChunkLoader);
    loader.* = .init(self.gpa, self.io, dir);
    self.loaders.appendAssumeCapacity(.{ .ptr = .{ .region = loader }, .dir = owned });
    return .from(McRegionChunkLoader, loader);
}

/// java: SaveHandler.loadWorldInfo()LWorldInfo;
pub fn loadWorldInfo(self: *SaveHandler) anyerror!?WorldInfo {
    for ([_][]const u8{ "level.dat", "level.dat_old" }) |name| {
        const path = try std.fs.path.join(self.gpa, &.{ self.save_directory, name });
        defer self.gpa.free(path);
        if (self.exists(path)) {
            if (readWorldInfo(self.gpa, self.io, path)) |info| {
                return info;
            } else |e| switch (e) {
                error.OutOfMemory => return error.OutOfMemory,
                else => stack_trace.warn("{s}: {s}", .{ path, @errorName(e) }),
            }
        }
    }
    return null;
}

pub fn readWorldInfo(gpa: std.mem.Allocator, io: std.Io, path: []const u8) !WorldInfo {
    const data = try std.Io.Dir.cwd().readFileAlloc(io, path, gpa, .unlimited);
    defer gpa.free(data);
    var in: std.Io.Reader = .fixed(data);
    const root = try CompressedStreamTools.func_1138_a(gpa, &in);
    defer root.destroy();
    try ChunkLoader.checkType(root, "Data", .compound);
    const tag = try root.getCompoundTag("Data");
    try checkInfoTypes(tag);
    return .init(gpa, tag);
}

// The casts of WorldInfo's constructor, which make Java fall back to the old file.
fn checkInfoTypes(tag: *NBTTagCompound) !void {
    const keys = [_]struct { []const u8, NBTBase.Kind }{
        .{ "RandomSeed", .long }, .{ "SpawnX", .int },       .{ "SpawnY", .int },
        .{ "SpawnZ", .int },      .{ "Time", .long },        .{ "LastPlayed", .long },
        .{ "SizeOnDisk", .long }, .{ "LevelName", .string }, .{ "version", .int },
        .{ "rainTime", .int },    .{ "raining", .byte },     .{ "thunderTime", .int },
        .{ "thundering", .byte }, .{ "Player", .compound },
    };
    for (keys) |key| try ChunkLoader.checkType(tag, key[0], key[1]);
    if (tag.hasKey("Player")) try ChunkLoader.checkType(try tag.getCompoundTag("Player"), "Dimension", .int);
}

/// java: SaveHandler.saveWorldInfoAndPlayer(LWorldInfo;Ljava/util/List;)V
pub fn saveWorldInfoAndPlayer(self: *SaveHandler, info: *WorldInfo, players: []const *EntityPlayer) anyerror!void {
    const data = try info.getNBTTagCompoundWithPlayer(self.gpa, self.io, players);
    try self.writeLevel(data);
}

/// java: SaveHandler.saveWorldInfo(LWorldInfo;)V
pub fn saveWorldInfo(self: *SaveHandler, info: *WorldInfo) anyerror!void {
    const data = try info.getNBTTagCompound(self.gpa, self.io);
    try self.writeLevel(data);
}

// The second half of both saves. Takes over `data`.
fn writeLevel(self: *SaveHandler, data: *NBTTagCompound) !void {
    const root = blk: {
        errdefer data.destroy();
        const root = try NBTTagCompound.init(self.gpa);
        errdefer root.destroy();
        try root.setTag("Data", &data.base);
        break :blk root;
    };
    defer root.destroy();

    const gpa = self.gpa;
    const new_path = try std.fs.path.join(gpa, &.{ self.save_directory, "level.dat_new" });
    defer gpa.free(new_path);
    const old_path = try std.fs.path.join(gpa, &.{ self.save_directory, "level.dat_old" });
    defer gpa.free(old_path);
    const path = try std.fs.path.join(gpa, &.{ self.save_directory, "level.dat" });
    defer gpa.free(path);

    self.writeCompressed(new_path, root) catch |e| switch (e) {
        error.OutOfMemory => return error.OutOfMemory,
        else => {
            stack_trace.warn("{s}: {s}", .{ new_path, @errorName(e) });
            return;
        },
    };
    if (self.exists(old_path)) delete(self.io, old_path);

    renameTo(self.io, path, old_path);
    if (self.exists(path)) delete(self.io, path);

    renameTo(self.io, new_path, path);
    if (self.exists(new_path)) delete(self.io, new_path);
}

// A compound that cannot be written still leaves what was written before the failure.
pub fn writeCompressed(self: *SaveHandler, path: []const u8, tag: *NBTTagCompound) !void {
    return writeCompressedFile(self.gpa, self.io, path, tag);
}

pub fn writeCompressedFile(gpa: std.mem.Allocator, io: std.Io, path: []const u8, tag: *NBTTagCompound) !void {
    var out: std.Io.Writer.Allocating = try .initCapacity(gpa, 4096);
    defer out.deinit();
    const written = CompressedStreamTools.writeGzippedCompoundToOutputStream(tag, &out.writer);
    try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = path, .data = out.written() });
    written catch |e| switch (e) {
        error.WriteFailed => return error.OutOfMemory,
        else => return e,
    };
}

// The caller frees the path.
/// java: SaveHandler.func_28113_a(Ljava/lang/String;)Ljava/io/File;
pub fn getMapFileFromName(self: *SaveHandler, gpa: std.mem.Allocator, name: []const u8) anyerror![]u8 {
    const file = try std.mem.concat(gpa, u8, &.{ name, ".dat" });
    defer gpa.free(file);
    return std.fs.path.join(gpa, &.{ self.data_directory, file });
}

// The server's half of ISaveHandler, which the client's classes lack.
pub fn getPlayerFileData(_: *SaveHandler) ?IPlayerFileData {
    return null;
}

pub fn flush(_: *SaveHandler) void {}
