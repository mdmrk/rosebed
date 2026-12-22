const std = @import("std");

// The regex `c\.(-?[0-9a-z]+)\.(-?[0-9a-z]+)\.dat`: its two groups when the whole name matches.
pub fn match(name: []const u8) ?[2][]const u8 {
    if (!std.mem.startsWith(u8, name, "c.") or !std.mem.endsWith(u8, name, ".dat") or name.len < 6) return null;
    var parts = std.mem.splitScalar(u8, name[2 .. name.len - 4], '.');
    const x = parts.next() orelse return null;
    const z = parts.next() orelse return null;
    if (parts.next() != null or !isNumber(x) or !isNumber(z)) return null;
    return .{ x, z };
}

fn isNumber(group: []const u8) bool {
    const digits = if (group.len > 0 and group[0] == '-') group[1..] else group;
    if (digits.len == 0) return false;
    for (digits) |c| {
        if (!std.ascii.isDigit(c) and !std.ascii.isLower(c)) return false;
    }
    return true;
}

/// java: ChunkFilePattern.accept(Ljava/io/File;Ljava/lang/String;)Z
pub fn accept(_: []const u8, name: []const u8) bool {
    return match(name) != null;
}
