const std = @import("std");

const NBTBase = @import("NBTBase.zig");

const NBTTagShort = @This();

pub const Base = NBTBase;

base: NBTBase,
short_value: i16 = 0,

/// java: NBTTagShort.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*NBTTagShort {
    const self = try gpa.create(NBTTagShort);
    self.* = .{ .base = .init(gpa, .short) };
    return self;
}

/// java: NBTTagShort.<init>(S)V
pub fn initValue(gpa: std.mem.Allocator, value: i16) std.mem.Allocator.Error!*NBTTagShort {
    const self = try init(gpa);
    self.short_value = value;
    return self;
}

pub fn destroy(self: *NBTTagShort) void {
    self.base.freeKey();
    self.base.gpa.destroy(self);
}

/// java: NBTTagShort.writeTagContents(Ljava/io/DataOutput;)V
pub fn writeTagContents(self: *NBTTagShort, w: *std.Io.Writer) NBTBase.WriteError!void {
    try w.writeInt(i16, self.short_value, .big);
}

/// java: NBTTagShort.readTagContents(Ljava/io/DataInput;)V
pub fn readTagContents(self: *NBTTagShort, r: *std.Io.Reader) NBTBase.ReadError!void {
    self.short_value = try r.takeInt(i16, .big);
}

/// java: NBTTagShort.getType()B
pub fn getType(_: *NBTTagShort) i8 {
    return 2;
}

/// java: NBTTagShort.toString()Ljava/lang/String;
pub fn toString(self: *const NBTTagShort, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    return std.fmt.allocPrint(gpa, "{d}", .{self.short_value});
}
