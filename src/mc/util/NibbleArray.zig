const std = @import("std");

const NibbleArray = @This();

data: []i8,

/// java: NibbleArray.<init>(I)V
pub fn init(gpa: std.mem.Allocator, size: i32) !NibbleArray {
    const data = try gpa.alloc(i8, @intCast(size >> 1));
    @memset(data, 0);
    return .{ .data = data };
}

/// java: NibbleArray.<init>([B)V
pub fn initBytes(data: []i8) NibbleArray {
    return .{ .data = data };
}

pub fn deinit(self: *NibbleArray, gpa: std.mem.Allocator) void {
    gpa.free(self.data);
}

/// java: NibbleArray.getNibble(III)I
pub fn getNibble(self: NibbleArray, x: i32, y: i32, z: i32) i32 {
    const index = (x << 11) | (z << 7) | y;
    const byte: i32 = self.data[@intCast(index >> 1)];
    return if (index & 1 == 0) byte & 15 else (byte >> 4) & 15;
}

/// java: NibbleArray.setNibble(IIII)V
pub fn setNibble(self: NibbleArray, x: i32, y: i32, z: i32, value: i32) void {
    const index = (x << 11) | (z << 7) | y;
    const i: usize = @intCast(index >> 1);
    const byte: i32 = self.data[i];
    self.data[i] = @truncate(if (index & 1 == 0) (byte & 240) | (value & 15) else (byte & 15) | ((value & 15) << 4));
}

/// java: NibbleArray.isValid()Z
pub fn isValid(self: NibbleArray) bool {
    _ = self;
    // Never null here: NBTTagCompound.getByteArray answers a missing tag with an empty array, not null.
    return true;
}
