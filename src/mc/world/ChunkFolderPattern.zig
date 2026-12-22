const std = @import("std");

// The regex `[0-9a-z]|([0-9a-z][0-9a-z])`.
fn matches(name: []const u8) bool {
    if (name.len < 1 or name.len > 2) return false;
    for (name) |c| {
        if (!std.ascii.isDigit(c) and !std.ascii.isLower(c)) return false;
    }
    return true;
}

/// java: ChunkFolderPattern.accept(Ljava/io/File;)Z
pub fn accept(io: std.Io, path: []const u8) bool {
    const stat = std.Io.Dir.cwd().statFile(io, path, .{}) catch return false;
    if (stat.kind == .directory) {
        return matches(std.fs.path.basename(path));
    } else {
        return false;
    }
}
