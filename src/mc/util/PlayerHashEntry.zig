const PlayerHash = @import("PlayerHash.zig");

const PlayerHashEntry = @This();

// Java's Object value is an opaque reference here: equality is identity.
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
pub fn equals(self: *const PlayerHashEntry, other: *const PlayerHashEntry) bool {
    if (self.getKey() == other.getKey()) {
        if (self.getValue() == other.getValue()) return true;
    }
    return false;
}

/// java: PlayerHashEntry.hashCode()I
pub fn hashCode(self: *const PlayerHashEntry) i32 {
    return PlayerHash.getHashCode(self.key);
}
