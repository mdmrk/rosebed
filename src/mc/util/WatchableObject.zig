const std = @import("std");

const ChunkCoordinates = @import("ChunkCoordinates.zig");
const ItemStack = @import("../item/ItemStack.zig");

const WatchableObject = @This();

pub const Object = union(enum(i32)) {
    byte: i8 = 0,
    short: i16 = 1,
    int: i32 = 2,
    float: f32 = 3,
    string: []const u8 = 4,
    item_stack: ItemStack = 5,
    chunk_coordinates: ChunkCoordinates = 6,

    /// java: DataWatcher.<clinit>()V (the dataTypes map is this union's tag)
    pub fn dataType(self: Object) i32 {
        return @backingInt(self);
    }

    pub fn equals(self: Object, other: Object) bool {
        if (std.meta.activeTag(self) != std.meta.activeTag(other)) return false;
        return switch (self) {
            .byte => |v| v == other.byte,
            .short => |v| v == other.short,
            .int => |v| v == other.int,
            // Float.equals compares floatToIntBits: every NaN is equal, 0.0 and -0.0 are not.
            .float => |v| floatToIntBits(v) == floatToIntBits(other.float),
            .string => |v| std.mem.eql(u8, v, other.string),
            // ItemStack has no equals in b1.7.3, so Java compares identity. A value here has
            // none, so treat every stack as a new instance.
            .item_stack => false,
            .chunk_coordinates => |v| v.equals(other.chunk_coordinates),
        };
    }

    pub fn dupe(self: Object, gpa: std.mem.Allocator) !Object {
        return switch (self) {
            .string => |v| .{ .string = try gpa.dupe(u8, v) },
            else => self,
        };
    }

    pub fn deinit(self: Object, gpa: std.mem.Allocator) void {
        switch (self) {
            .string => |v| gpa.free(v),
            else => {},
        }
    }

    pub fn floatToIntBits(v: f32) u32 {
        return if (std.math.isNan(v)) 0x7fc00000 else @bitCast(v);
    }
};

object_type: i32,
data_value_id: i32,
watched_object: Object,
is_watching: bool,

/// java: WatchableObject.<init>(IILjava/lang/Object;)V
pub fn init(object_type: i32, data_value_id: i32, watched_object: Object) WatchableObject {
    return .{
        .data_value_id = data_value_id,
        .watched_object = watched_object,
        .object_type = object_type,
        .is_watching = true,
    };
}

/// java: WatchableObject.getDataValueId()I
pub fn getDataValueId(self: WatchableObject) i32 {
    return self.data_value_id;
}

/// java: WatchableObject.setObject(Ljava/lang/Object;)V
pub fn setObject(self: *WatchableObject, watched_object: Object) void {
    self.watched_object = watched_object;
}

/// java: WatchableObject.getObject()Ljava/lang/Object;
pub fn getObject(self: WatchableObject) Object {
    return self.watched_object;
}

/// java: WatchableObject.getObjectType()I
pub fn getObjectType(self: WatchableObject) i32 {
    return self.object_type;
}

/// java: WatchableObject.getWatching()Z
pub fn getWatching(self: WatchableObject) bool {
    return self.is_watching;
}

/// java: WatchableObject.setWatching(Z)V
pub fn setWatching(self: *WatchableObject, watching: bool) void {
    self.is_watching = watching;
}
