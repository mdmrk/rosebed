const std = @import("std");

const java = @import("java");

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const IChunkLoader = @import("IChunkLoader.zig");
const PlayerNBTManager = @import("PlayerNBTManager.zig");
const RegionFileCache = @import("RegionFileCache.zig");
const WorldInfo = @import("WorldInfo.zig");
const WorldProvider = @import("WorldProvider.zig");
const WorldProviderHell = @import("WorldProviderHell.zig");

const SaveOldDir = @This();

// The client extends SaveHandler, the server PlayerNBTManager; this is both.
pub const Base = PlayerNBTManager;

base: PlayerNBTManager,

/// java: SaveOldDir.<init>(Ljava/io/File;Ljava/lang/String;Z)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, saves_dir: []const u8, name: []const u8, create_players: bool) !SaveOldDir {
    var base: PlayerNBTManager = try .init(gpa, io, saves_dir, name, create_players);
    base.base.kind = .save_old_dir;
    return .{ .base = base };
}

pub fn deinit(self: *SaveOldDir) void {
    self.base.deinit();
}

/// java: SaveOldDir.getChunkLoader(LWorldProvider;)LIChunkLoader;
pub fn getChunkLoader(self: *SaveOldDir, provider: *WorldProvider) anyerror!IChunkLoader {
    const handler = &self.base.base;
    const dir = handler.getSaveDirectory();
    if (java.oop.instanceOf(WorldProviderHell, provider)) {
        const nether = try std.fs.path.join(handler.gpa, &.{ dir, "DIM-1" });
        errdefer handler.gpa.free(nether);
        std.Io.Dir.cwd().createDirPath(handler.io, nether) catch {};
        return handler.newRegionLoader(nether, nether);
    } else {
        return handler.newRegionLoader(dir, null);
    }
}

/// java: SaveOldDir.saveWorldInfoAndPlayer(LWorldInfo;Ljava/util/List;)V
pub fn saveWorldInfoAndPlayer(self: *SaveOldDir, info: *WorldInfo, players: []const *EntityPlayer) anyerror!void {
    info.setSaveVersion(19132);
    try self.base.saveWorldInfoAndPlayer(info, players);
}

/// java: SaveOldDir.func_22093_e()V
pub fn flush(self: *SaveOldDir) void {
    RegionFileCache.func_22192_a(self.base.base.io);
}
