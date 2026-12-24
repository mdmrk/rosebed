const std = @import("std");

const java = @import("java");

const SoundPoolEntry = @import("SoundPoolEntry.zig");

const SoundPool = @This();

const Entries = std.ArrayList(*SoundPoolEntry);

gpa: std.mem.Allocator,
rand: java.Random,
name_to_sound_pool_entries_mapping: std.StringHashMapUnmanaged(Entries) = .empty,
all_sound_pool_entries: Entries = .empty,
number_of_sound_pool_entries: i32 = 0,
field_1657_b: bool = true,

/// java: SoundPool.<init>()V
pub fn init(gpa: std.mem.Allocator) SoundPool {
    return .{ .gpa = gpa, .rand = .initUnseeded() };
}

pub fn deinit(self: *SoundPool) void {
    var it = self.name_to_sound_pool_entries_mapping.iterator();
    while (it.next()) |kv| {
        self.gpa.free(kv.key_ptr.*);
        kv.value_ptr.deinit(self.gpa);
    }
    self.name_to_sound_pool_entries_mapping.deinit(self.gpa);
    for (self.all_sound_pool_entries.items) |entry| entry.deinit(self.gpa);
    self.all_sound_pool_entries.deinit(self.gpa);
}

/// java: SoundPool.addSound(Ljava/lang/String;Ljava/io/File;)LSoundPoolEntry;
pub fn addSound(self: *SoundPool, file_name: []const u8, file: []const u8) !*SoundPoolEntry {
    var name = file_name[0 .. std.mem.indexOfScalar(u8, file_name, '.') orelse return error.StringIndexOutOfBounds];
    if (self.field_1657_b) {
        // Resource names are ASCII, so the other Unicode digits Java accepts cannot occur.
        while (true) {
            if (name.len == 0) return error.StringIndexOutOfBounds;
            if (!std.ascii.isDigit(name[name.len - 1])) break;
            name = name[0 .. name.len - 1];
        }
    }

    try self.name_to_sound_pool_entries_mapping.ensureUnusedCapacity(self.gpa, 1);
    const key = try self.gpa.dupe(u8, name);
    std.mem.replaceScalar(u8, key, '/', '.');
    const slot = self.name_to_sound_pool_entries_mapping.getOrPutAssumeCapacity(key);
    if (slot.found_existing) {
        self.gpa.free(key);
    } else {
        slot.value_ptr.* = .empty;
    }

    try slot.value_ptr.ensureUnusedCapacity(self.gpa, 1);
    try self.all_sound_pool_entries.ensureUnusedCapacity(self.gpa, 1);
    const entry = try SoundPoolEntry.init(self.gpa, file_name, file);
    slot.value_ptr.appendAssumeCapacity(entry);
    self.all_sound_pool_entries.appendAssumeCapacity(entry);
    self.number_of_sound_pool_entries +%= 1;
    return entry;
}

/// java: SoundPool.getRandomSoundFromSoundPool(Ljava/lang/String;)LSoundPoolEntry;
pub fn getRandomSoundFromSoundPool(self: *SoundPool, name: []const u8) ?*SoundPoolEntry {
    const entries = self.name_to_sound_pool_entries_mapping.getPtr(name) orelse return null;
    return entries.items[@intCast(self.rand.nextIntBound(@intCast(entries.items.len)))];
}

/// java: SoundPool.getRandomSound()LSoundPoolEntry;
pub fn getRandomSound(self: *SoundPool) ?*SoundPoolEntry {
    const all = self.all_sound_pool_entries.items;
    return if (all.len == 0) null else all[@intCast(self.rand.nextIntBound(@intCast(all.len)))];
}
