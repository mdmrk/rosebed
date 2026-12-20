const std = @import("std");

const java = @import("java");

const PlayerHashEntry = @import("PlayerHashEntry.zig");

const PlayerHash = @This();

pub const Value = PlayerHashEntry.Value;

hash_array: []?*PlayerHashEntry,
num_hash_elements: i32 = 0,
capacity: i32 = 12,
percent_usable: f32 = 12.0 / 16.0,
field_950_e: i32 = 0,

/// java: PlayerHash.<init>()V
pub fn init(gpa: std.mem.Allocator) !PlayerHash {
    const slots = try gpa.alloc(?*PlayerHashEntry, 16);
    @memset(slots, null);
    return .{ .hash_array = slots };
}

pub fn deinit(self: *PlayerHash, gpa: std.mem.Allocator) void {
    for (self.hash_array) |head| {
        var e = head;
        while (e) |entry| {
            e = entry.next_entry;
            gpa.destroy(entry);
        }
    }
    gpa.free(self.hash_array);
}

/// java: PlayerHash.getHashedKey(J)I
fn getHashedKey(k: i64) i32 {
    return hash(java.int.l2i(k ^ java.int.lushr(k, 32)));
}

/// java: PlayerHash.hash(I)I
fn hash(h: i32) i32 {
    const a = h ^ (java.int.iushr(h, 20) ^ java.int.iushr(h, 12));
    return a ^ (java.int.iushr(a, 7) ^ java.int.iushr(a, 4));
}

/// java: PlayerHash.getHashIndex(II)I
fn getHashIndex(h: i32, length: i32) i32 {
    return h & (length -% 1);
}

fn len(self: *const PlayerHash) i32 {
    return @intCast(self.hash_array.len);
}

/// java: PlayerHash.getValueByKey(J)Ljava/lang/Object;
pub fn getValueByKey(self: *const PlayerHash, key: i64) Value {
    const h = getHashedKey(key);
    var e = self.hash_array[@intCast(getHashIndex(h, self.len()))];
    while (e) |entry| : (e = entry.next_entry) {
        if (entry.key == key) return entry.value;
    }
    return null;
}

/// java: PlayerHash.add(JLjava/lang/Object;)V
pub fn add(self: *PlayerHash, gpa: std.mem.Allocator, key: i64, value: Value) !void {
    const h = getHashedKey(key);
    const idx = getHashIndex(h, self.len());
    var e = self.hash_array[@intCast(idx)];
    while (e) |entry| : (e = entry.next_entry) {
        if (entry.key == key) entry.value = value;
    }
    self.field_950_e +%= 1;
    try self.createKey(gpa, h, key, value, idx);
}

/// java: PlayerHash.resizeTable(I)V
fn resizeTable(self: *PlayerHash, gpa: std.mem.Allocator, new_len: i32) !void {
    if (self.len() == 1073741824) {
        self.capacity = std.math.maxInt(i32);
    } else {
        const next = try gpa.alloc(?*PlayerHashEntry, @intCast(new_len));
        @memset(next, null);
        self.copyHashTableTo(next);
        gpa.free(self.hash_array);
        self.hash_array = next;
        self.capacity = java.int.f2i(@as(f32, @floatFromInt(new_len)) * self.percent_usable);
    }
}

/// java: PlayerHash.copyHashTableTo([LPlayerHashEntry;)V
fn copyHashTableTo(self: *PlayerHash, dest: []?*PlayerHashEntry) void {
    const dest_len: i32 = @intCast(dest.len);
    for (self.hash_array) |*slot| {
        var cur = slot.*;
        if (cur != null) {
            slot.* = null;
            while (true) {
                const next = cur.?.next_entry;
                const idx: usize = @intCast(getHashIndex(cur.?.field_1026_d, dest_len));
                cur.?.next_entry = dest[idx];
                dest[idx] = cur;
                cur = next;
                if (next == null) break;
            }
        }
    }
}

/// java: PlayerHash.remove(J)Ljava/lang/Object;
pub fn remove(self: *PlayerHash, key: i64) Value {
    const entry = self.removeKey(key);
    return if (entry) |e| e.value else null;
}

// The removed entry is handed back to the caller, who owns it (Java leaves it to the GC).
/// java: PlayerHash.removeKey(J)LPlayerHashEntry;
pub fn removeKey(self: *PlayerHash, key: i64) ?*PlayerHashEntry {
    const h = getHashedKey(key);
    const idx: usize = @intCast(getHashIndex(h, self.len()));
    var prev = self.hash_array[idx];
    var cur = prev;
    while (cur) |entry| {
        const next = entry.next_entry;
        if (entry.key == key) {
            self.field_950_e +%= 1;
            self.num_hash_elements -%= 1;
            if (prev == cur) {
                self.hash_array[idx] = next;
            } else {
                prev.?.next_entry = next;
            }
            return entry;
        }
        prev = cur;
        cur = next;
    }
    return cur;
}

/// java: PlayerHash.createKey(IJLjava/lang/Object;I)V
fn createKey(self: *PlayerHash, gpa: std.mem.Allocator, slot_hash: i32, key: i64, value: Value, idx: i32) !void {
    const head = self.hash_array[@intCast(idx)];
    const entry = try gpa.create(PlayerHashEntry);
    entry.* = .init(slot_hash, key, value, head);
    self.hash_array[@intCast(idx)] = entry;
    const old = self.num_hash_elements;
    self.num_hash_elements +%= 1;
    if (old >= self.capacity) try self.resizeTable(gpa, 2 *% self.len());
}

/// java: PlayerHash.getHashCode(J)I
pub fn getHashCode(key: i64) i32 {
    return getHashedKey(key);
}
