const std = @import("std");

const RegionFile = @import("RegionFile.zig");

const RegionFileChunkBuffer = @This();

// The ByteArrayOutputStream it extends.
buf: std.Io.Writer.Allocating,
region: *RegionFile,
field_22283_b: i32,
field_22285_c: i32,

/// java: RegionFileChunkBuffer.<init>(LRegionFile;II)V
pub fn init(gpa: std.mem.Allocator, region: *RegionFile, x: i32, z: i32) std.mem.Allocator.Error!RegionFileChunkBuffer {
    const buf: std.Io.Writer.Allocating = try .initCapacity(gpa, 8096);
    region.retain();
    return .{ .buf = buf, .region = region, .field_22283_b = x, .field_22285_c = z };
}

pub fn deinit(self: *RegionFileChunkBuffer) void {
    self.buf.deinit();
    self.region.release();
}

/// java: RegionFileChunkBuffer.close()V
pub fn close(self: *RegionFileChunkBuffer) !void {
    const data = self.buf.written();
    try self.region.write(self.field_22283_b, self.field_22285_c, data, @intCast(data.len));
}
