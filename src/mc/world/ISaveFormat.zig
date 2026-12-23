const std = @import("std");

const IProgressUpdate = @import("../util/IProgressUpdate.zig");
const ISaveHandler = @import("ISaveHandler.zig");
const WorldInfo = @import("WorldInfo.zig");

const ISaveFormat = @This();

pub const SaveFormatComparator = @import("SaveFormatComparator.zig");

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    getFormatName: *const fn (*anyopaque) []const u8,
    getSaveLoader: *const fn (*anyopaque, []const u8, bool) anyerror!ISaveHandler,
    getSaveList: *const fn (*anyopaque, std.mem.Allocator) anyerror![]*SaveFormatComparator,
    flushCache: *const fn (*anyopaque) void,
    getWorldInfo: *const fn (*anyopaque, []const u8) anyerror!?WorldInfo,
    deleteWorldDirectory: *const fn (*anyopaque, []const u8) anyerror!void,
    renameWorld: *const fn (*anyopaque, []const u8, []const u8) anyerror!void,
    isOldMapFormat: *const fn (*anyopaque, []const u8) anyerror!bool,
    convertMapFormat: *const fn (*anyopaque, []const u8, IProgressUpdate) anyerror!bool,
};

/// java: ISaveFormat.func_22178_a()Ljava/lang/String;
pub fn getFormatName(self: ISaveFormat) []const u8 {
    return self.vtable.getFormatName(self.ptr);
}

/// java: ISaveFormat.getSaveLoader(Ljava/lang/String;Z)LISaveHandler;
pub fn getSaveLoader(self: ISaveFormat, name: []const u8, create_players: bool) anyerror!ISaveHandler {
    return self.vtable.getSaveLoader(self.ptr, name, create_players);
}

/// java: ISaveFormat.func_22176_b()Ljava/util/List;
pub fn getSaveList(self: ISaveFormat, gpa: std.mem.Allocator) anyerror![]*SaveFormatComparator {
    return self.vtable.getSaveList(self.ptr, gpa);
}

/// java: ISaveFormat.flushCache()V
pub fn flushCache(self: ISaveFormat) void {
    self.vtable.flushCache(self.ptr);
}

/// java: ISaveFormat.func_22173_b(Ljava/lang/String;)LWorldInfo;
pub fn getWorldInfo(self: ISaveFormat, name: []const u8) anyerror!?WorldInfo {
    return self.vtable.getWorldInfo(self.ptr, name);
}

/// java: ISaveFormat.func_22172_c(Ljava/lang/String;)V
pub fn deleteWorldDirectory(self: ISaveFormat, name: []const u8) anyerror!void {
    return self.vtable.deleteWorldDirectory(self.ptr, name);
}

/// java: ISaveFormat.func_22170_a(Ljava/lang/String;Ljava/lang/String;)V
pub fn renameWorld(self: ISaveFormat, name: []const u8, new_name: []const u8) anyerror!void {
    return self.vtable.renameWorld(self.ptr, name, new_name);
}

/// java: ISaveFormat.isOldMapFormat(Ljava/lang/String;)Z
pub fn isOldMapFormat(self: ISaveFormat, name: []const u8) anyerror!bool {
    return self.vtable.isOldMapFormat(self.ptr, name);
}

/// java: ISaveFormat.convertMapFormat(Ljava/lang/String;LIProgressUpdate;)Z
pub fn convertMapFormat(self: ISaveFormat, name: []const u8, progress: IProgressUpdate) anyerror!bool {
    return self.vtable.convertMapFormat(self.ptr, name, progress);
}
