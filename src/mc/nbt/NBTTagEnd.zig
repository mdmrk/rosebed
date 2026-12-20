const std = @import("std");

const NBTBase = @import("NBTBase.zig");

const NBTTagEnd = @This();

pub const Base = NBTBase;

base: NBTBase,

/// java: NBTTagEnd.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*NBTTagEnd {
    const self = try gpa.create(NBTTagEnd);
    self.* = .{ .base = .init(gpa, .end) };
    return self;
}

pub fn destroy(self: *NBTTagEnd) void {
    self.base.freeKey();
    self.base.gpa.destroy(self);
}

/// java: NBTTagEnd.readTagContents(Ljava/io/DataInput;)V
pub fn readTagContents(_: *NBTTagEnd, _: *std.Io.Reader) NBTBase.ReadError!void {}

/// java: NBTTagEnd.writeTagContents(Ljava/io/DataOutput;)V
pub fn writeTagContents(_: *NBTTagEnd, _: *std.Io.Writer) NBTBase.WriteError!void {}

/// java: NBTTagEnd.getType()B
pub fn getType(_: *NBTTagEnd) i8 {
    return 0;
}

/// java: NBTTagEnd.toString()Ljava/lang/String;
pub fn toString(_: *const NBTTagEnd, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    return gpa.dupe(u8, "END");
}
