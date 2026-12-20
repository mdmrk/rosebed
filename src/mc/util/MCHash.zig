const std = @import("std");

const java = @import("java");

const MCHashEntry = @import("MCHashEntry.zig");

const MCHash = @This();

pub const Value = MCHashEntry.Value;

slots: []?*MCHashEntry,
count: i32 = 0,
threshold: i32 = 12,
grow_factor: f32 = 12.0 / 16.0,
version_stamp: i32 = 0,

/// java: MCHash.<init>()V
pub fn init(gpa: std.mem.Allocator) !MCHash {
    const slots = try gpa.alloc(?*MCHashEntry, 16);
    @memset(slots, null);
    return .{ .slots = slots };
}

pub fn deinit(self: *MCHash, gpa: std.mem.Allocator) void {
    for (self.slots) |head| {
        var e = head;
        while (e) |entry| {
            e = entry.next_entry;
            gpa.destroy(entry);
        }
    }
    gpa.free(self.slots);
}

/// java: MCHash.computeHash(I)I
fn computeHash(h: i32) i32 {
    const a = h ^ (java.int.iushr(h, 20) ^ java.int.iushr(h, 12));
    return a ^ (java.int.iushr(a, 7) ^ java.int.iushr(a, 4));
}

/// java: MCHash.getSlotIndex(II)I
fn getSlotIndex(h: i32, length: i32) i32 {
    return h & (length -% 1);
}

fn len(self: *const MCHash) i32 {
    return @intCast(self.slots.len);
}

/// java: MCHash.lookup(I)Ljava/lang/Object;
pub fn lookup(self: *const MCHash, key: i32) Value {
    const h = computeHash(key);
    var e = self.slots[@intCast(getSlotIndex(h, self.len()))];
    while (e) |entry| : (e = entry.next_entry) {
        if (entry.hash_entry == key) return entry.value_entry;
    }
    return null;
}

/// java: MCHash.containsItem(I)Z
pub fn containsItem(self: *const MCHash, key: i32) bool {
    return self.lookupEntry(key) != null;
}

/// java: MCHash.lookupEntry(I)LMCHashEntry;
pub fn lookupEntry(self: *const MCHash, key: i32) ?*MCHashEntry {
    const h = computeHash(key);
    var e = self.slots[@intCast(getSlotIndex(h, self.len()))];
    while (e) |entry| : (e = entry.next_entry) {
        if (entry.hash_entry == key) return entry;
    }
    return null;
}

/// java: MCHash.addKey(ILjava/lang/Object;)V
pub fn addKey(self: *MCHash, gpa: std.mem.Allocator, key: i32, value: Value) !void {
    const h = computeHash(key);
    const idx = getSlotIndex(h, self.len());
    var e = self.slots[@intCast(idx)];
    while (e) |entry| : (e = entry.next_entry) {
        if (entry.hash_entry == key) entry.value_entry = value;
    }
    self.version_stamp +%= 1;
    try self.insert(gpa, h, key, value, idx);
}

/// java: MCHash.grow(I)V
fn grow(self: *MCHash, gpa: std.mem.Allocator, new_len: i32) !void {
    if (self.len() == 1073741824) {
        self.threshold = std.math.maxInt(i32);
    } else {
        const next = try gpa.alloc(?*MCHashEntry, @intCast(new_len));
        @memset(next, null);
        self.copyTo(next);
        gpa.free(self.slots);
        self.slots = next;
        self.threshold = java.int.f2i(@as(f32, @floatFromInt(new_len)) * self.grow_factor);
    }
}

/// java: MCHash.copyTo([LMCHashEntry;)V
fn copyTo(self: *MCHash, dest: []?*MCHashEntry) void {
    const dest_len: i32 = @intCast(dest.len);
    for (self.slots) |*slot| {
        var cur = slot.*;
        if (cur != null) {
            slot.* = null;
            while (true) {
                const next = cur.?.next_entry;
                const idx: usize = @intCast(getSlotIndex(cur.?.slot_hash, dest_len));
                cur.?.next_entry = dest[idx];
                dest[idx] = cur;
                cur = next;
                if (next == null) break;
            }
        }
    }
}

/// java: MCHash.removeObject(I)Ljava/lang/Object;
pub fn removeObject(self: *MCHash, key: i32) Value {
    const entry = self.removeEntry(key);
    return if (entry) |e| e.value_entry else null;
}

// The removed entry is handed back to the caller, who owns it (Java leaves it to the GC).
/// java: MCHash.removeEntry(I)LMCHashEntry;
pub fn removeEntry(self: *MCHash, key: i32) ?*MCHashEntry {
    const h = computeHash(key);
    const idx: usize = @intCast(getSlotIndex(h, self.len()));
    var prev = self.slots[idx];
    var cur = prev;
    while (cur) |entry| {
        const next = entry.next_entry;
        if (entry.hash_entry == key) {
            self.version_stamp +%= 1;
            self.count -%= 1;
            if (prev == cur) {
                self.slots[idx] = next;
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

/// java: MCHash.clearMap()V
pub fn clearMap(self: *MCHash, gpa: std.mem.Allocator) void {
    self.version_stamp +%= 1;
    for (self.slots) |*slot| {
        var e = slot.*;
        while (e) |entry| {
            e = entry.next_entry;
            gpa.destroy(entry);
        }
        slot.* = null;
    }
    self.count = 0;
}

/// java: MCHash.insert(IILjava/lang/Object;I)V
fn insert(self: *MCHash, gpa: std.mem.Allocator, slot_hash: i32, key: i32, value: Value, idx: i32) !void {
    const head = self.slots[@intCast(idx)];
    const entry = try gpa.create(MCHashEntry);
    entry.* = .init(slot_hash, key, value, head);
    self.slots[@intCast(idx)] = entry;
    const old = self.count;
    self.count +%= 1;
    if (old >= self.threshold) try self.grow(gpa, 2 *% self.len());
}

/// java: MCHash.getHash(I)I
pub fn getHash(key: i32) i32 {
    return computeHash(key);
}
