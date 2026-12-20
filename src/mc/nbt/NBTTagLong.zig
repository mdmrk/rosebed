const std = @import("std");

const NBTBase = @import("NBTBase.zig");

const NBTTagLong = @This();

pub const Base = NBTBase;

base: NBTBase,
long_value: i64 = 0,

/// java: NBTTagLong.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*NBTTagLong {
    const self = try gpa.create(NBTTagLong);
    self.* = .{ .base = .init(gpa, .long) };
    return self;
}

/// java: NBTTagLong.<init>(J)V
pub fn initValue(gpa: std.mem.Allocator, value: i64) std.mem.Allocator.Error!*NBTTagLong {
    const self = try init(gpa);
    self.long_value = value;
    return self;
}

pub fn destroy(self: *NBTTagLong) void {
    self.base.freeKey();
    self.base.gpa.destroy(self);
}

/// java: NBTTagLong.writeTagContents(Ljava/io/DataOutput;)V
pub fn writeTagContents(self: *NBTTagLong, w: *std.Io.Writer) NBTBase.WriteError!void {
    try w.writeInt(i64, self.long_value, .big);
}

/// java: NBTTagLong.readTagContents(Ljava/io/DataInput;)V
pub fn readTagContents(self: *NBTTagLong, r: *std.Io.Reader) NBTBase.ReadError!void {
    self.long_value = try r.takeInt(i64, .big);
}

/// java: NBTTagLong.getType()B
pub fn getType(_: *NBTTagLong) i8 {
    return 4;
}

/// java: NBTTagLong.toString()Ljava/lang/String;
pub fn toString(self: *const NBTTagLong, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    return std.fmt.allocPrint(gpa, "{d}", .{self.long_value});
}
