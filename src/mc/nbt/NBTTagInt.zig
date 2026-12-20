const std = @import("std");

const NBTBase = @import("NBTBase.zig");

const NBTTagInt = @This();

pub const Base = NBTBase;

base: NBTBase,
int_value: i32 = 0,

/// java: NBTTagInt.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*NBTTagInt {
    const self = try gpa.create(NBTTagInt);
    self.* = .{ .base = .init(gpa, .int) };
    return self;
}

/// java: NBTTagInt.<init>(I)V
pub fn initValue(gpa: std.mem.Allocator, value: i32) std.mem.Allocator.Error!*NBTTagInt {
    const self = try init(gpa);
    self.int_value = value;
    return self;
}

pub fn destroy(self: *NBTTagInt) void {
    self.base.freeKey();
    self.base.gpa.destroy(self);
}

/// java: NBTTagInt.writeTagContents(Ljava/io/DataOutput;)V
pub fn writeTagContents(self: *NBTTagInt, w: *std.Io.Writer) NBTBase.WriteError!void {
    try w.writeInt(i32, self.int_value, .big);
}

/// java: NBTTagInt.readTagContents(Ljava/io/DataInput;)V
pub fn readTagContents(self: *NBTTagInt, r: *std.Io.Reader) NBTBase.ReadError!void {
    self.int_value = try r.takeInt(i32, .big);
}

/// java: NBTTagInt.getType()B
pub fn getType(_: *NBTTagInt) i8 {
    return 3;
}

/// java: NBTTagInt.toString()Ljava/lang/String;
pub fn toString(self: *const NBTTagInt, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    return std.fmt.allocPrint(gpa, "{d}", .{self.int_value});
}
