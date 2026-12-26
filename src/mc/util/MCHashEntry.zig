const std = @import("std");

const MCHash = @import("MCHash.zig");

const MCHashEntry = @This();

// Java's Object value is an opaque reference here: who needs its class has to name it.
pub const Value = ?*anyopaque;

hash_entry: i32,
value_entry: Value,
next_entry: ?*MCHashEntry,
slot_hash: i32,

/// java: MCHashEntry.<init>(IILjava/lang/Object;LMCHashEntry;)V
pub fn init(slot_hash: i32, hash_entry: i32, value: Value, next: ?*MCHashEntry) MCHashEntry {
    return .{ .value_entry = value, .next_entry = next, .hash_entry = hash_entry, .slot_hash = slot_hash };
}

/// java: MCHashEntry.getHash()I
pub fn getHash(self: *const MCHashEntry) i32 {
    return self.hash_entry;
}

/// java: MCHashEntry.getValue()Ljava/lang/Object;
pub fn getValue(self: *const MCHashEntry) Value {
    return self.value_entry;
}

// V is the class of the values; without an `equals` of its own they are compared by identity.
// A null `other` also stands for what is not an entry.
/// java: MCHashEntry.equals(Ljava/lang/Object;)Z
pub fn equals(self: *const MCHashEntry, comptime V: type, other: ?*const MCHashEntry) bool {
    const entry = other orelse return false;
    if (self.getHash() != entry.getHash()) return false;
    if (self.getValue() == entry.getValue()) return true;
    if (!@hasDecl(V, "equals")) return false;
    const a: *const V = @ptrCast(@alignCast(self.getValue() orelse return false));
    const b: *const V = @ptrCast(@alignCast(entry.getValue() orelse return false));
    return a.equals(b);
}

/// java: MCHashEntry.hashCode()I
pub fn hashCode(self: *const MCHashEntry) i32 {
    return MCHash.getHash(self.hash_entry);
}

/// java: MCHashEntry.toString()Ljava/lang/String;
pub fn toString(self: *const MCHashEntry, comptime V: type, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    const value: *const V = @ptrCast(@alignCast(self.getValue() orelse
        return std.fmt.allocPrint(gpa, "{d}=null", .{self.getHash()})));
    const text = try value.toString(gpa);
    defer gpa.free(text);
    return std.fmt.allocPrint(gpa, "{d}={s}", .{ self.getHash(), text });
}
