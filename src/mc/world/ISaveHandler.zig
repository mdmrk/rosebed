const std = @import("std");

const java = @import("java");
const oop = java.oop;

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const IChunkLoader = @import("IChunkLoader.zig");
const IPlayerFileData = @import("IPlayerFileData.zig");
const WorldInfo = @import("WorldInfo.zig");
const WorldProvider = @import("WorldProvider.zig");

const ISaveHandler = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    loadWorldInfo: *const fn (*anyopaque) anyerror!?WorldInfo,
    checkSessionLock: *const fn (*anyopaque) anyerror!void,
    getChunkLoader: *const fn (*anyopaque, *WorldProvider) anyerror!?IChunkLoader,
    saveWorldInfoAndPlayer: *const fn (*anyopaque, *WorldInfo, []const *EntityPlayer) anyerror!void,
    saveWorldInfo: *const fn (*anyopaque, *WorldInfo) anyerror!void,
    getMapFileFromName: *const fn (*anyopaque, std.mem.Allocator, []const u8) anyerror!?[]u8,
    getPlayerFileData: *const fn (*anyopaque) ?IPlayerFileData,
    flush: *const fn (*anyopaque) void,
};

pub fn from(comptime T: type, impl: *T) ISaveHandler {
    const gen = struct {
        const dispatched = @hasField(T, "kind") or @hasDecl(T, "Base");

        fn cast(p: *anyopaque) *T {
            return @ptrCast(@alignCast(p));
        }
        fn load(p: *anyopaque) anyerror!?WorldInfo {
            if (dispatched) return oop.virtual(T, "loadWorldInfo", cast(p), .{});
            return cast(p).loadWorldInfo();
        }
        fn lock(p: *anyopaque) anyerror!void {
            if (dispatched) return oop.virtual(T, "checkSessionLock", cast(p), .{});
            return cast(p).checkSessionLock();
        }
        fn loader(p: *anyopaque, provider: *WorldProvider) anyerror!?IChunkLoader {
            if (dispatched) return try oop.virtual(T, "getChunkLoader", cast(p), .{provider});
            return cast(p).getChunkLoader(provider);
        }
        fn saveAll(p: *anyopaque, info: *WorldInfo, list: []const *EntityPlayer) anyerror!void {
            if (dispatched) return oop.virtual(T, "saveWorldInfoAndPlayer", cast(p), .{ info, list });
            return cast(p).saveWorldInfoAndPlayer(info, list);
        }
        fn save(p: *anyopaque, info: *WorldInfo) anyerror!void {
            if (dispatched) return oop.virtual(T, "saveWorldInfo", cast(p), .{info});
            return cast(p).saveWorldInfo(info);
        }
        fn mapFile(p: *anyopaque, gpa: std.mem.Allocator, name: []const u8) anyerror!?[]u8 {
            if (dispatched) return try oop.virtual(T, "getMapFileFromName", cast(p), .{ gpa, name });
            return cast(p).getMapFileFromName(gpa, name);
        }
        fn players(p: *anyopaque) ?IPlayerFileData {
            if (dispatched) return oop.virtual(T, "getPlayerFileData", cast(p), .{});
            return null;
        }
        fn flushSave(p: *anyopaque) void {
            if (dispatched) oop.virtual(T, "flush", cast(p), .{});
        }
        const vtable: VTable = .{
            .loadWorldInfo = load,
            .checkSessionLock = lock,
            .getChunkLoader = loader,
            .saveWorldInfoAndPlayer = saveAll,
            .saveWorldInfo = save,
            .getMapFileFromName = mapFile,
            .getPlayerFileData = players,
            .flush = flushSave,
        };
    };
    return .{ .ptr = impl, .vtable = &gen.vtable };
}

/// java: ISaveHandler.loadWorldInfo()LWorldInfo;
pub fn loadWorldInfo(self: ISaveHandler) anyerror!?WorldInfo {
    return self.vtable.loadWorldInfo(self.ptr);
}

/// java: ISaveHandler.func_22150_b()V
pub fn checkSessionLock(self: ISaveHandler) anyerror!void {
    return self.vtable.checkSessionLock(self.ptr);
}

/// java: ISaveHandler.getChunkLoader(LWorldProvider;)LIChunkLoader;
pub fn getChunkLoader(self: ISaveHandler, provider: *WorldProvider) anyerror!?IChunkLoader {
    return self.vtable.getChunkLoader(self.ptr, provider);
}

/// java: ISaveHandler.saveWorldInfoAndPlayer(LWorldInfo;Ljava/util/List;)V
pub fn saveWorldInfoAndPlayer(self: ISaveHandler, info: *WorldInfo, players: []const *EntityPlayer) anyerror!void {
    return self.vtable.saveWorldInfoAndPlayer(self.ptr, info, players);
}

/// java: ISaveHandler.saveWorldInfo(LWorldInfo;)V
pub fn saveWorldInfo(self: ISaveHandler, info: *WorldInfo) anyerror!void {
    return self.vtable.saveWorldInfo(self.ptr, info);
}

// The caller frees the path.
/// java: ISaveHandler.func_28113_a(Ljava/lang/String;)Ljava/io/File;
pub fn getMapFileFromName(self: ISaveHandler, gpa: std.mem.Allocator, name: []const u8) anyerror!?[]u8 {
    return self.vtable.getMapFileFromName(self.ptr, gpa, name);
}

/// java: ISaveHandler.func_22090_d()LIPlayerFileData;
pub fn getPlayerFileData(self: ISaveHandler) ?IPlayerFileData {
    return self.vtable.getPlayerFileData(self.ptr);
}

/// java: ISaveHandler.func_22093_e()V
pub fn flush(self: ISaveHandler) void {
    self.vtable.flush(self.ptr);
}
