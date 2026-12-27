const std = @import("std");

const PlayerHash = @import("PlayerHash.zig");

const PlayerHashEntry = @This();

pub const Value = ?*anyopaque;

key: i64,
value: Value,
next_entry: ?*PlayerHashEntry,
field_1026_d: i32,

/// java: PlayerHashEntry.<init>(IJLjava/lang/Object;LPlayerHashEntry;)V
pub fn init(slot_hash: i32, key: i64, value: Value, next: ?*PlayerHashEntry) PlayerHashEntry {
    return .{ .value = value, .next_entry = next, .key = key, .field_1026_d = slot_hash };
}

/// java: PlayerHashEntry.func_736_a()J
pub fn getKey(self: *const PlayerHashEntry) i64 {
    return self.key;
}

/// java: PlayerHashEntry.func_735_b()Ljava/lang/Object;
pub fn getValue(self: *const PlayerHashEntry) Value {
    return self.value;
}

/// java: PlayerHashEntry.equals(Ljava/lang/Object;)Z
pub fn equals(self: *const PlayerHashEntry, comptime V: type, other: ?*const PlayerHashEntry) bool {
    const entry = other orelse return false;
    if (self.getKey() != entry.getKey()) return false;
    if (self.getValue() == entry.getValue()) return true;
    if (!@hasDecl(V, "equals")) return false;
    const a: *const V = @ptrCast(@alignCast(self.getValue() orelse return false));
    const b: *const V = @ptrCast(@alignCast(entry.getValue() orelse return false));
    return a.equals(b);
}

/// java: PlayerHashEntry.hashCode()I
pub fn hashCode(self: *const PlayerHashEntry) i32 {
    return PlayerHash.getHashCode(self.key);
}

/// java: PlayerHashEntry.toString()Ljava/lang/String;
pub fn toString(self: *const PlayerHashEntry, comptime V: type, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    const value: *const V = @ptrCast(@alignCast(self.getValue() orelse
        return std.fmt.allocPrint(gpa, "{d}=null", .{self.getKey()})));
    const text = try value.toString(gpa);
    defer gpa.free(text);
    return std.fmt.allocPrint(gpa, "{d}={s}", .{ self.getKey(), text });
}
