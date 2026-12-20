const MCHash = @import("MCHash.zig");

const MCHashEntry = @This();

// Java's Object value is an opaque reference here: equality is identity.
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

/// java: MCHashEntry.equals(Ljava/lang/Object;)Z
pub fn equals(self: *const MCHashEntry, other: *const MCHashEntry) bool {
    if (self.getHash() == other.getHash()) {
        if (self.getValue() == other.getValue()) return true;
    }
    return false;
}

/// java: MCHashEntry.hashCode()I
pub fn hashCode(self: *const MCHashEntry) i32 {
    return MCHash.getHash(self.hash_entry);
}
