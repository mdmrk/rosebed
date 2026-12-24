const std = @import("std");

const SoundPoolEntry = @This();

sound_name: []const u8,
// The java.net.URL of a local file; only the sound library reads it, so the file path stands in.
sound_url: []const u8,

/// java: SoundPoolEntry.<init>(Ljava/lang/String;Ljava/net/URL;)V
pub fn init(gpa: std.mem.Allocator, sound_name: []const u8, sound_url: []const u8) !*SoundPoolEntry {
    const self = try gpa.create(SoundPoolEntry);
    errdefer gpa.destroy(self);
    const name = try gpa.dupe(u8, sound_name);
    errdefer gpa.free(name);
    self.* = .{ .sound_name = name, .sound_url = try gpa.dupe(u8, sound_url) };
    return self;
}

pub fn deinit(self: *SoundPoolEntry, gpa: std.mem.Allocator) void {
    gpa.free(self.sound_name);
    gpa.free(self.sound_url);
    gpa.destroy(self);
}
