const std = @import("std");

const oop = @import("java").oop;

const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const CompressedStreamTools = @import("../misc/CompressedStreamTools.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const IChunkLoader = @import("IChunkLoader.zig");
const IPlayerFileData = @import("IPlayerFileData.zig");
const SaveHandler = @import("SaveHandler.zig");
const WorldInfo = @import("WorldInfo.zig");
const WorldProvider = @import("WorldProvider.zig");

const PlayerNBTManager = @This();

// The server's SaveHandler: the same code under other names, plus the player files.
pub const Base = SaveHandler;

base: SaveHandler,

/// java: PlayerNBTManager.<init>(Ljava/io/File;Ljava/lang/String;Z)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, saves_dir: []const u8, name: []const u8, create_players: bool) !PlayerNBTManager {
    var base: SaveHandler = try .init(gpa, io, saves_dir, name, create_players);
    base.kind = .player_nbt_manager;
    return .{ .base = base };
}

pub fn deinit(self: *PlayerNBTManager) void {
    self.base.deinit();
}

/// java: PlayerNBTManager.getWorldDir()Ljava/io/File;
pub fn getWorldDir(self: *PlayerNBTManager) []const u8 {
    return self.base.getSaveDirectory();
}

/// java: PlayerNBTManager.func_22091_b()V
pub fn checkSessionLock(self: *PlayerNBTManager) anyerror!void {
    return self.base.checkSessionLock();
}

/// java: PlayerNBTManager.func_22092_a(LWorldProvider;)LIChunkLoader;
pub fn getChunkLoader(self: *PlayerNBTManager, provider: *WorldProvider) anyerror!IChunkLoader {
    return self.base.getChunkLoader(provider);
}

/// java: PlayerNBTManager.func_22096_c()LWorldInfo;
pub fn loadWorldInfo(self: *PlayerNBTManager) anyerror!?WorldInfo {
    return self.base.loadWorldInfo();
}

/// java: PlayerNBTManager.func_22095_a(LWorldInfo;Ljava/util/List;)V
pub fn saveWorldInfoAndPlayer(self: *PlayerNBTManager, info: *WorldInfo, players: []const *EntityPlayer) anyerror!void {
    return self.base.saveWorldInfoAndPlayer(info, players);
}

/// java: PlayerNBTManager.func_22094_a(LWorldInfo;)V
pub fn saveWorldInfo(self: *PlayerNBTManager, info: *WorldInfo) anyerror!void {
    return self.base.saveWorldInfo(info);
}

/// java: PlayerNBTManager.writePlayerData(LEntityPlayer;)V
pub fn writePlayerData(self: *PlayerNBTManager, player: *EntityPlayer) anyerror!void {
    self.tryWritePlayerData(player) catch |e| switch (e) {
        error.OutOfMemory => return error.OutOfMemory,
        else => std.log.warn("Failed to save player data for {s}", .{player.username}),
    };
}

fn tryWritePlayerData(self: *PlayerNBTManager, player: *EntityPlayer) !void {
    const gpa = self.base.gpa;
    const io = self.base.io;
    const tag = try NBTTagCompound.init(gpa);
    defer tag.destroy();
    oop.cast(Entity, player).writeToNBT(tag);
    const tmp = try std.fs.path.join(gpa, &.{ self.base.players_directory, "_tmp_.dat" });
    defer gpa.free(tmp);
    const path = try self.playerPath(player.username);
    defer gpa.free(path);
    try self.base.writeCompressed(tmp, tag);
    const exists = if (std.Io.Dir.cwd().access(io, path, .{})) |_| true else |_| false;
    if (exists) SaveHandler.delete(io, path);

    SaveHandler.renameTo(io, tmp, path);
}

fn playerPath(self: *PlayerNBTManager, name: []const u8) ![]u8 {
    const gpa = self.base.gpa;
    const file = try std.mem.concat(gpa, u8, &.{ name, ".dat" });
    defer gpa.free(file);
    return std.fs.path.join(gpa, &.{ self.base.players_directory, file });
}

/// java: PlayerNBTManager.readPlayerData(LEntityPlayer;)V
pub fn readPlayerData(self: *PlayerNBTManager, player: *EntityPlayer) anyerror!void {
    const tag = try self.getPlayerData(player.username);
    if (tag) |t| {
        defer t.destroy();
        // Java's exception goes on to the login, which turns the player away.
        try EntityPlayer.checkTags(t);
        oop.cast(Entity, player).readFromNBT(t);
    }
}

// The caller destroys the tag.
/// java: PlayerNBTManager.getPlayerData(Ljava/lang/String;)LNBTTagCompound;
pub fn getPlayerData(self: *PlayerNBTManager, name: []const u8) !?*NBTTagCompound {
    return self.readPlayerFile(name) catch |e| switch (e) {
        error.OutOfMemory => return error.OutOfMemory,
        else => {
            std.log.warn("Failed to load player data for {s}", .{name});
            return null;
        },
    };
}

fn readPlayerFile(self: *PlayerNBTManager, name: []const u8) !?*NBTTagCompound {
    const gpa = self.base.gpa;
    const path = try self.playerPath(name);
    defer gpa.free(path);
    std.Io.Dir.cwd().access(self.base.io, path, .{}) catch return null;
    const data = try std.Io.Dir.cwd().readFileAlloc(self.base.io, path, gpa, .unlimited);
    defer gpa.free(data);
    var in: std.Io.Reader = .fixed(data);
    return try CompressedStreamTools.func_1138_a(gpa, &in);
}

/// java: PlayerNBTManager.func_22090_d()LIPlayerFileData;
pub fn getPlayerFileData(self: *PlayerNBTManager) ?IPlayerFileData {
    return .from(PlayerNBTManager, self);
}

/// java: PlayerNBTManager.func_22093_e()V
pub fn flush(_: *PlayerNBTManager) void {}

// The caller frees the path.
/// java: PlayerNBTManager.func_28111_b(Ljava/lang/String;)Ljava/io/File;
pub fn getMapFileFromName(self: *PlayerNBTManager, gpa: std.mem.Allocator, name: []const u8) anyerror![]u8 {
    return self.base.getMapFileFromName(gpa, name);
}
