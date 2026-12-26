const std = @import("std");

const java = @import("java");
const oop = java.oop;

const CompressedStreamTools = @import("../misc/CompressedStreamTools.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const NBTTagShort = @import("../nbt/NBTTagShort.zig");
const ChunkLoader = @import("../world/ChunkLoader.zig");
const ISaveHandler = @import("../world/ISaveHandler.zig");
const SaveHandler = @import("../world/SaveHandler.zig");
const MapDataBase = @import("MapDataBase.zig");

const MapStorage = @This();

const stack_trace = std.log.scoped(.stack_trace);

gpa: std.mem.Allocator,
io: std.Io,
save_handler: ?ISaveHandler,
loaded_data_map: java.HashMap([]const u8, *MapDataBase, java.StringContext) = .empty,
loaded_data_list: std.ArrayList(*MapDataBase) = .empty,
// Objects setData replaced. Callers may still hold them, so they live as long as the storage.
replaced: std.ArrayList(*MapDataBase) = .empty,
id_counts: java.HashMap([]const u8, i16, java.StringContext) = .empty,

/// java: MapStorage.<init>(LISaveHandler;)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, save_handler: ?ISaveHandler) MapStorage {
    var self: MapStorage = .{ .gpa = gpa, .io = io, .save_handler = save_handler };
    self.loadIdCounts();
    return self;
}

pub fn deinit(self: *MapStorage) void {
    const gpa = self.gpa;
    for (self.loaded_data_list.items) |data| oop.virtual(MapDataBase, "destroy", data, .{});
    for (self.replaced.items) |data| oop.virtual(MapDataBase, "destroy", data, .{});
    self.loaded_data_list.deinit(gpa);
    self.replaced.deinit(gpa);
    var keys = self.loaded_data_map.iterator();
    while (keys.next()) |node| gpa.free(node.key);
    self.loaded_data_map.deinit(gpa);
    self.clearIdCounts();
    self.id_counts.deinit(gpa);
}

fn clearIdCounts(self: *MapStorage) void {
    var it = self.id_counts.iterator();
    while (it.next()) |node| self.gpa.free(node.key);
    self.id_counts.clear(self.gpa);
}

// The key of a new entry is copied; an existing one keeps its own.
fn putData(self: *MapStorage, name: []const u8, data: *MapDataBase) std.mem.Allocator.Error!void {
    try self.loaded_data_list.ensureUnusedCapacity(self.gpa, 1);
    if (self.loaded_data_map.getPtr(name)) |value| {
        value.* = data;
    } else {
        const key = try self.gpa.dupe(u8, name);
        errdefer self.gpa.free(key);
        _ = try self.loaded_data_map.put(self.gpa, key, data);
    }
    self.loaded_data_list.appendAssumeCapacity(data);
}

fn putIdCount(self: *MapStorage, name: []const u8, value: i16) std.mem.Allocator.Error!void {
    if (self.id_counts.getPtr(name)) |count| {
        count.* = value;
    } else {
        const key = try self.gpa.dupe(u8, name);
        errdefer self.gpa.free(key);
        _ = try self.id_counts.put(self.gpa, key, value);
    }
}

/// java: MapStorage.loadData(Ljava/lang/Class;Ljava/lang/String;)LMapDataBase;
pub fn loadData(self: *MapStorage, comptime T: type, name: []const u8) std.mem.Allocator.Error!?*MapDataBase {
    if (self.loaded_data_map.get(name)) |data| return data;

    var found: ?*MapDataBase = null;
    if (self.save_handler) |handler| {
        // An object that fails to read is kept, with whatever it had read.
        self.readData(T, handler, name, &found) catch |e| stack_trace.warn("{t}", .{e});
    }

    if (found) |data| {
        errdefer oop.virtual(MapDataBase, "destroy", data, .{});
        try self.putData(name, data);
    }

    return found;
}

fn readData(self: *MapStorage, comptime T: type, handler: ISaveHandler, name: []const u8, found: *?*MapDataBase) !void {
    const gpa = self.gpa;
    const path = try handler.getMapFileFromName(gpa, name) orelse return;
    defer gpa.free(path);
    const cwd = std.Io.Dir.cwd();
    cwd.access(self.io, path, .{}) catch return;
    const data = oop.cast(MapDataBase, try T.init(gpa, name));
    found.* = data;

    const bytes = try cwd.readFileAlloc(self.io, path, gpa, .unlimited);
    defer gpa.free(bytes);
    var reader: std.Io.Reader = .fixed(bytes);
    const root = try CompressedStreamTools.func_1138_a(gpa, &reader);
    defer root.base.deinit();
    try ChunkLoader.checkType(root, "data", .compound);
    try oop.virtual(MapDataBase, "readFromNBT", data, .{try root.getCompoundTag("data")});
}

/// java: MapStorage.setData(Ljava/lang/String;LMapDataBase;)V
pub fn setData(self: *MapStorage, name: []const u8, data: *MapDataBase) std.mem.Allocator.Error!void {
    try self.replaced.ensureUnusedCapacity(self.gpa, 1);
    if (self.loaded_data_map.get(name)) |old| {
        const at = std.mem.indexOfScalar(*MapDataBase, self.loaded_data_list.items, old).?;
        _ = self.loaded_data_list.orderedRemove(at);
        if (old != data) self.replaced.appendAssumeCapacity(old);
    }

    try self.putData(name, data);
}

/// java: MapStorage.saveAllData()V
pub fn saveAllData(self: *MapStorage) void {
    var i: usize = 0;
    while (i < self.loaded_data_list.items.len) : (i += 1) {
        const data = self.loaded_data_list.items[i];
        if (data.isDirty()) {
            self.saveData(data);
            data.setDirty(false);
        }
    }
}

/// java: MapStorage.saveData(LMapDataBase;)V
fn saveData(self: *MapStorage, data: *MapDataBase) void {
    if (self.save_handler) |handler| {
        self.writeData(handler, data) catch |e| stack_trace.warn("{t}", .{e});
    }
}

fn writeData(self: *MapStorage, handler: ISaveHandler, data: *MapDataBase) !void {
    const gpa = self.gpa;
    const path = try handler.getMapFileFromName(gpa, data.name) orelse return;
    defer gpa.free(path);
    const root = try NBTTagCompound.init(gpa);
    defer root.base.deinit();
    {
        const tag = try NBTTagCompound.init(gpa);
        errdefer tag.base.deinit();
        try oop.virtual(MapDataBase, "writeToNBT", data, .{tag});
        try root.setCompoundTag("data", tag);
    }
    try SaveHandler.writeCompressedFile(gpa, self.io, path, root);
}

/// java: MapStorage.loadIdCounts()V
fn loadIdCounts(self: *MapStorage) void {
    self.readIdCounts() catch |e| stack_trace.warn("{t}", .{e});
}

fn readIdCounts(self: *MapStorage) !void {
    const gpa = self.gpa;
    self.clearIdCounts();
    const handler = self.save_handler orelse return;
    const path = try handler.getMapFileFromName(gpa, "idcounts") orelse return;
    defer gpa.free(path);
    const cwd = std.Io.Dir.cwd();
    cwd.access(self.io, path, .{}) catch return;
    const bytes = try cwd.readFileAlloc(self.io, path, gpa, .unlimited);
    defer gpa.free(bytes);
    var reader: std.Io.Reader = .fixed(bytes);
    const root = try CompressedStreamTools.func_1141_a(gpa, &reader);
    defer root.base.deinit();

    for (root.values()) |entry| {
        if (oop.instanceOf(NBTTagShort, entry.tag)) {
            const tag = oop.cast(NBTTagShort, entry.tag);
            try self.putIdCount(tag.base.getKey(), tag.short_value);
        }
    }
}

/// java: MapStorage.getUniqueDataId(Ljava/lang/String;)I
pub fn getUniqueDataId(self: *MapStorage, name: []const u8) std.mem.Allocator.Error!i32 {
    var id: i16 = 0;
    if (self.id_counts.get(name)) |last| id = last +% 1;

    try self.putIdCount(name, id);
    if (self.save_handler) |handler| {
        self.writeIdCounts(handler) catch |e| stack_trace.warn("{t}", .{e});
    }
    return id;
}

fn writeIdCounts(self: *MapStorage, handler: ISaveHandler) !void {
    const gpa = self.gpa;
    const path = try handler.getMapFileFromName(gpa, "idcounts") orelse return;
    defer gpa.free(path);
    const root = try NBTTagCompound.init(gpa);
    defer root.base.deinit();
    var it = self.id_counts.iterator();
    while (it.next()) |node| try root.setShort(node.key, node.value);

    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    const written = CompressedStreamTools.func_1139_a(root, &out.writer);
    try std.Io.Dir.cwd().writeFile(self.io, .{ .sub_path = path, .data = out.written() });
    try written;
}
