const std = @import("std");

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const IChunkLoader = @import("IChunkLoader.zig");
const WorldInfo = @import("WorldInfo.zig");
const WorldProvider = @import("WorldProvider.zig");

const SaveHandlerMP = @This();

/// java: SaveHandlerMP.<init>()V
pub fn init() SaveHandlerMP {
    return .{};
}

/// java: SaveHandlerMP.loadWorldInfo()LWorldInfo;
pub fn loadWorldInfo(_: *SaveHandlerMP) anyerror!?WorldInfo {
    return null;
}

/// java: SaveHandlerMP.func_22150_b()V
pub fn checkSessionLock(_: *SaveHandlerMP) anyerror!void {}

/// java: SaveHandlerMP.getChunkLoader(LWorldProvider;)LIChunkLoader;
pub fn getChunkLoader(_: *SaveHandlerMP, _: *WorldProvider) anyerror!?IChunkLoader {
    return null;
}

/// java: SaveHandlerMP.saveWorldInfoAndPlayer(LWorldInfo;Ljava/util/List;)V
pub fn saveWorldInfoAndPlayer(_: *SaveHandlerMP, _: *WorldInfo, _: []const *EntityPlayer) anyerror!void {}

/// java: SaveHandlerMP.saveWorldInfo(LWorldInfo;)V
pub fn saveWorldInfo(_: *SaveHandlerMP, _: *WorldInfo) anyerror!void {}

/// java: SaveHandlerMP.func_28113_a(Ljava/lang/String;)Ljava/io/File;
pub fn getMapFileFromName(_: *SaveHandlerMP, _: std.mem.Allocator, _: []const u8) anyerror!?[]u8 {
    return null;
}
