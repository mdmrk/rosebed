const std = @import("std");

const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const MapData = @import("MapData.zig");

const MapDataBase = @This();

pub const Kind = enum {
    map_data,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .map_data => MapData,
        };
    }
};

pub const ReadError = std.mem.Allocator.Error || error{ IndexOutOfBounds, ClassCast };

kind: Kind,
name: []u8,
dirty: bool = false,

/// java: MapDataBase.<init>(Ljava/lang/String;)V
pub fn init(gpa: std.mem.Allocator, kind: Kind, name: []const u8) std.mem.Allocator.Error!MapDataBase {
    return .{ .kind = kind, .name = try gpa.dupe(u8, name) };
}

// Releases the object; every subclass overrides it.
pub fn destroy(_: *MapDataBase) void {
    unreachable;
}

// Abstract.
pub fn readFromNBT(_: *MapDataBase, _: *NBTTagCompound) ReadError!void {
    unreachable;
}

// Abstract.
pub fn writeToNBT(_: *MapDataBase, _: *NBTTagCompound) std.mem.Allocator.Error!void {
    unreachable;
}

/// java: MapDataBase.markDirty()V
pub fn markDirty(self: *MapDataBase) void {
    self.setDirty(true);
}

/// java: MapDataBase.setDirty(Z)V
pub fn setDirty(self: *MapDataBase, dirty: bool) void {
    self.dirty = dirty;
}

/// java: MapDataBase.isDirty()Z
pub fn isDirty(self: *const MapDataBase) bool {
    return self.dirty;
}
