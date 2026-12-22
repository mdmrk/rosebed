const std = @import("std");

const ChunkFilePattern = @import("ChunkFilePattern.zig");

const ChunkFile = @This();

// Borrowed.
path: []const u8,
x: i32,
z: i32,

/// java: ChunkFile.<init>(Ljava/io/File;)V
pub fn init(path: []const u8) std.fmt.ParseIntError!ChunkFile {
    if (ChunkFilePattern.match(std.fs.path.basename(path))) |groups| {
        return .{
            .path = path,
            .x = try std.fmt.parseInt(i32, groups[0], 36),
            .z = try std.fmt.parseInt(i32, groups[1], 36),
        };
    }
    return .{ .path = path, .x = 0, .z = 0 };
}

/// java: ChunkFile.func_22322_a(LChunkFile;)I
pub fn func_22322_a(self: *const ChunkFile, other: *const ChunkFile) i32 {
    const x = self.x >> 5;
    const other_x = other.x >> 5;
    if (x == other_x) {
        const z = self.z >> 5;
        const other_z = other.z >> 5;
        return z -% other_z;
    } else {
        return x -% other_x;
    }
}

/// java: ChunkFile.func_22324_a()Ljava/io/File;
pub fn func_22324_a(self: *const ChunkFile) []const u8 {
    return self.path;
}

/// java: ChunkFile.func_22323_b()I
pub fn func_22323_b(self: *const ChunkFile) i32 {
    return self.x;
}

/// java: ChunkFile.func_22321_c()I
pub fn func_22321_c(self: *const ChunkFile) i32 {
    return self.z;
}

/// java: ChunkFile.compareTo(Ljava/lang/Object;)I
pub fn compareTo(self: *const ChunkFile, other: *const ChunkFile) i32 {
    return self.func_22322_a(other);
}
