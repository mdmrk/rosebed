const std = @import("std");

const NBTBase = @import("NBTBase.zig");

const NBTTagByte = @This();

pub const Base = NBTBase;

base: NBTBase,
byte_value: i8 = 0,

/// java: NBTTagByte.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*NBTTagByte {
    const self = try gpa.create(NBTTagByte);
    self.* = .{ .base = .init(gpa, .byte) };
    return self;
}

/// java: NBTTagByte.<init>(B)V
pub fn initValue(gpa: std.mem.Allocator, value: i8) std.mem.Allocator.Error!*NBTTagByte {
    const self = try init(gpa);
    self.byte_value = value;
    return self;
}

pub fn destroy(self: *NBTTagByte) void {
    self.base.freeKey();
    self.base.gpa.destroy(self);
}

/// java: NBTTagByte.writeTagContents(Ljava/io/DataOutput;)V
pub fn writeTagContents(self: *NBTTagByte, w: *std.Io.Writer) NBTBase.WriteError!void {
    try w.writeInt(i8, self.byte_value, .big);
}

/// java: NBTTagByte.readTagContents(Ljava/io/DataInput;)V
pub fn readTagContents(self: *NBTTagByte, r: *std.Io.Reader) NBTBase.ReadError!void {
    self.byte_value = try r.takeInt(i8, .big);
}

/// java: NBTTagByte.getType()B
pub fn getType(_: *NBTTagByte) i8 {
    return 1;
}

/// java: NBTTagByte.toString()Ljava/lang/String;
pub fn toString(self: *const NBTTagByte, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    return std.fmt.allocPrint(gpa, "{d}", .{self.byte_value});
}
