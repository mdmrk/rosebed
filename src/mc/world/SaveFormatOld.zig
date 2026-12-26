const std = @import("std");

const java = @import("java");
const oop = java.oop;

const CompressedStreamTools = @import("../misc/CompressedStreamTools.zig");
const IProgressUpdate = @import("../util/IProgressUpdate.zig");
const ChunkLoader = @import("ChunkLoader.zig");
const ISaveFormat = @import("ISaveFormat.zig");
const ISaveHandler = @import("ISaveHandler.zig");
const PlayerNBTManager = @import("PlayerNBTManager.zig");
const SaveConverterMcRegion = @import("SaveConverterMcRegion.zig");
const SaveFormatComparator = @import("SaveFormatComparator.zig");
const SaveHandler = @import("SaveHandler.zig");
const SaveOldDir = @import("SaveOldDir.zig");
const WorldInfo = @import("WorldInfo.zig");

const SaveFormatOld = @This();

// Where Java prints the stack trace of an exception and goes on.
const stack_trace = std.log.scoped(.stack_trace);

pub const Kind = enum {
    save_format_old,
    save_converter_mc_region,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .save_format_old => SaveFormatOld,
            .save_converter_mc_region => SaveConverterMcRegion,
        };
    }
};

// Java leaves the handlers it hands out to the garbage collector; here the format owns them.
const Handler = union(enum) { plain: *SaveHandler, manager: *PlayerNBTManager, old_dir: *SaveOldDir };

kind: Kind = .save_format_old,
gpa: std.mem.Allocator,
io: std.Io,
field_22180_a: []u8,
// The dedicated server's class hands out another handler.
is_server: bool = false,
handlers: std.ArrayList(Handler) = .empty,

/// java: SaveFormatOld.<init>(Ljava/io/File;)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, dir: []const u8) !SaveFormatOld {
    if (!exists(io, dir)) std.Io.Dir.cwd().createDirPath(io, dir) catch {};
    return .{ .gpa = gpa, .io = io, .field_22180_a = try gpa.dupe(u8, dir) };
}

pub fn deinit(self: *SaveFormatOld) void {
    for (self.handlers.items) |handler| {
        switch (handler) {
            inline else => |p| {
                p.deinit();
                self.gpa.destroy(p);
            },
        }
    }
    self.handlers.deinit(self.gpa);
    self.gpa.free(self.field_22180_a);
}

pub fn exists(io: std.Io, path: []const u8) bool {
    std.Io.Dir.cwd().access(io, path, .{}) catch return false;
    return true;
}

pub fn isDirectory(io: std.Io, path: []const u8) bool {
    const stat = std.Io.Dir.cwd().statFile(io, path, .{}) catch return false;
    return stat.kind == .directory;
}

// File.listFiles: full paths in the order the file system gives, null for what cannot be listed.
pub fn listFiles(arena: std.mem.Allocator, io: std.Io, path: []const u8) std.mem.Allocator.Error!?[]const []const u8 {
    var dir = std.Io.Dir.cwd().openDir(io, path, .{ .iterate = true }) catch return null;
    defer dir.close(io);
    var files: std.ArrayList([]const u8) = .empty;
    var it = dir.iterate();
    while (it.next(io) catch return null) |entry| {
        try files.append(arena, try std.fs.path.join(arena, &.{ path, entry.name }));
    }
    return files.items;
}

/// java: SaveFormatOld.func_22178_a()Ljava/lang/String;
pub fn getFormatName(_: *SaveFormatOld) []const u8 {
    return "Old Format";
}

// The caller frees the list with `freeSaveList`.
/// java: SaveFormatOld.func_22176_b()Ljava/util/List;
pub fn getSaveList(self: *SaveFormatOld, gpa: std.mem.Allocator) anyerror![]*SaveFormatComparator {
    var list: std.ArrayList(*SaveFormatComparator) = .empty;
    errdefer {
        for (list.items) |save| save.destroy(gpa);
        list.deinit(gpa);
    }

    var i: i32 = 0;
    while (i < 5) : (i += 1) {
        var name_buf: [16]u8 = undefined;
        const name = std.fmt.bufPrint(&name_buf, "World{d}", .{i + 1}) catch unreachable;
        var found = try self.getWorldInfo(name);
        if (found) |*info| {
            defer info.deinit();
            try list.ensureUnusedCapacity(gpa, 1);
            list.appendAssumeCapacity(try .init(gpa, name, "", info.getLastTimePlayed(), info.getSizeOnDisk(), false));
        }
    }

    return list.toOwnedSlice(gpa);
}

pub fn freeSaveList(gpa: std.mem.Allocator, list: []*SaveFormatComparator) void {
    for (list) |save| save.destroy(gpa);
    gpa.free(list);
}

/// java: SaveFormatOld.flushCache()V
pub fn flushCache(_: *SaveFormatOld) void {}

// The caller deinits the info.
/// java: SaveFormatOld.func_22173_b(Ljava/lang/String;)LWorldInfo;
pub fn getWorldInfo(self: *SaveFormatOld, name: []const u8) anyerror!?WorldInfo {
    const world = try std.fs.path.join(self.gpa, &.{ self.field_22180_a, name });
    defer self.gpa.free(world);
    if (!exists(self.io, world)) return null;
    for ([_][]const u8{ "level.dat", "level.dat_old" }) |file| {
        const path = try std.fs.path.join(self.gpa, &.{ world, file });
        defer self.gpa.free(path);
        if (exists(self.io, path)) {
            if (SaveHandler.readWorldInfo(self.gpa, self.io, path)) |info| {
                return info;
            } else |e| switch (e) {
                error.OutOfMemory => return error.OutOfMemory,
                else => stack_trace.warn("{s}: {s}", .{ path, @errorName(e) }),
            }
        }
    }
    return null;
}

/// java: SaveFormatOld.func_22170_a(Ljava/lang/String;Ljava/lang/String;)V
pub fn renameWorld(self: *SaveFormatOld, name: []const u8, new_name: []const u8) anyerror!void {
    const world = try std.fs.path.join(self.gpa, &.{ self.field_22180_a, name });
    defer self.gpa.free(world);
    if (!exists(self.io, world)) return;
    const path = try std.fs.path.join(self.gpa, &.{ world, "level.dat" });
    defer self.gpa.free(path);
    if (exists(self.io, path)) {
        self.writeLevelName(path, new_name) catch |e| switch (e) {
            error.OutOfMemory => return error.OutOfMemory,
            else => stack_trace.warn("{s}: {s}", .{ path, @errorName(e) }),
        };
    }
}

// The body of the `try` in func_22170_a.
fn writeLevelName(self: *SaveFormatOld, path: []const u8, new_name: []const u8) !void {
    const data = try std.Io.Dir.cwd().readFileAlloc(self.io, path, self.gpa, .unlimited);
    defer self.gpa.free(data);
    var in: std.Io.Reader = .fixed(data);
    const root = try CompressedStreamTools.func_1138_a(self.gpa, &in);
    defer root.destroy();
    try ChunkLoader.checkType(root, "Data", .compound);
    const tag = try root.getCompoundTag("Data");
    try tag.setString("LevelName", new_name);
    try SaveHandler.writeCompressedFile(self.gpa, self.io, path, root);
}

/// java: SaveFormatOld.func_22172_c(Ljava/lang/String;)V
pub fn deleteWorldDirectory(self: *SaveFormatOld, name: []const u8) anyerror!void {
    var heap: std.heap.ArenaAllocator = .init(self.gpa);
    defer heap.deinit();
    const arena = heap.allocator();
    const world = try std.fs.path.join(arena, &.{ self.field_22180_a, name });
    if (exists(self.io, world)) {
        const files = try listFiles(arena, self.io, world) orelse return error.NullPointerException;
        try func_22179_a(arena, self.io, files);
        SaveHandler.delete(self.io, world);
    }
}

/// java: SaveFormatOld.func_22179_a([Ljava/io/File;)V
pub fn func_22179_a(arena: std.mem.Allocator, io: std.Io, files: []const []const u8) error{ OutOfMemory, NullPointerException }!void {
    for (files) |file| {
        if (isDirectory(io, file)) {
            const inner = try listFiles(arena, io, file) orelse return error.NullPointerException;
            try func_22179_a(arena, io, inner);
        }

        SaveHandler.delete(io, file);
    }
}

// The handler is the format's: it lasts until `deinit`.
/// java: SaveFormatOld.getSaveLoader(Ljava/lang/String;Z)LISaveHandler;
pub fn getSaveLoader(self: *SaveFormatOld, name: []const u8, create_players: bool) anyerror!ISaveHandler {
    if (self.is_server) return self.newHandler(PlayerNBTManager, .manager, name, create_players);
    return self.newHandler(SaveHandler, .plain, name, create_players);
}

pub fn newHandler(self: *SaveFormatOld, comptime T: type, comptime tag: std.meta.Tag(Handler), name: []const u8, create_players: bool) !ISaveHandler {
    try self.handlers.ensureUnusedCapacity(self.gpa, 1);
    const handler = try self.gpa.create(T);
    errdefer self.gpa.destroy(handler);
    handler.* = try .init(self.gpa, self.io, self.field_22180_a, name, create_players);
    self.handlers.appendAssumeCapacity(@unionInit(Handler, @tagName(tag), handler));
    return .from(T, handler);
}

/// java: SaveFormatOld.isOldMapFormat(Ljava/lang/String;)Z
pub fn isOldMapFormat(_: *SaveFormatOld, _: []const u8) anyerror!bool {
    return false;
}

/// java: SaveFormatOld.convertMapFormat(Ljava/lang/String;LIProgressUpdate;)Z
pub fn convertMapFormat(_: *SaveFormatOld, _: []const u8, _: IProgressUpdate) anyerror!bool {
    return false;
}

pub fn interface(self: *SaveFormatOld) ISaveFormat {
    const gen = struct {
        fn cast(p: *anyopaque) *SaveFormatOld {
            return @ptrCast(@alignCast(p));
        }
        fn formatName(p: *anyopaque) []const u8 {
            return oop.virtual(SaveFormatOld, "getFormatName", cast(p), .{});
        }
        fn saveLoader(p: *anyopaque, name: []const u8, create_players: bool) anyerror!ISaveHandler {
            return oop.virtual(SaveFormatOld, "getSaveLoader", cast(p), .{ name, create_players });
        }
        fn saveList(p: *anyopaque, gpa: std.mem.Allocator) anyerror![]*SaveFormatComparator {
            return oop.virtual(SaveFormatOld, "getSaveList", cast(p), .{gpa});
        }
        fn flush(p: *anyopaque) void {
            oop.virtual(SaveFormatOld, "flushCache", cast(p), .{});
        }
        fn worldInfo(p: *anyopaque, name: []const u8) anyerror!?WorldInfo {
            return cast(p).getWorldInfo(name);
        }
        fn delete(p: *anyopaque, name: []const u8) anyerror!void {
            return cast(p).deleteWorldDirectory(name);
        }
        fn rename(p: *anyopaque, name: []const u8, new_name: []const u8) anyerror!void {
            return cast(p).renameWorld(name, new_name);
        }
        fn isOld(p: *anyopaque, name: []const u8) anyerror!bool {
            return oop.virtual(SaveFormatOld, "isOldMapFormat", cast(p), .{name});
        }
        fn convert(p: *anyopaque, name: []const u8, progress: IProgressUpdate) anyerror!bool {
            return oop.virtual(SaveFormatOld, "convertMapFormat", cast(p), .{ name, progress });
        }
        const vtable: ISaveFormat.VTable = .{
            .getFormatName = formatName,
            .getSaveLoader = saveLoader,
            .getSaveList = saveList,
            .flushCache = flush,
            .getWorldInfo = worldInfo,
            .deleteWorldDirectory = delete,
            .renameWorld = rename,
            .isOldMapFormat = isOld,
            .convertMapFormat = convert,
        };
    };
    return .{ .ptr = self, .vtable = &gen.vtable };
}
