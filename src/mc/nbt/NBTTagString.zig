const std = @import("std");

const java = @import("java");

const NBTBase = @import("NBTBase.zig");

const NBTTagString = @This();

pub const Base = NBTBase;

base: NBTBase,
// Java holds the caller's String. The tag keeps its own copy. null only exists until readTagContents.
string_value: ?[]u8 = null,

/// java: NBTTagString.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*NBTTagString {
    const self = try gpa.create(NBTTagString);
    self.* = .{ .base = .init(gpa, .string) };
    return self;
}

/// java: NBTTagString.<init>(Ljava/lang/String;)V
// The IllegalArgumentException for a null string cannot happen: a Zig slice is never null.
pub fn initValue(gpa: std.mem.Allocator, value: []const u8) std.mem.Allocator.Error!*NBTTagString {
    const self = try init(gpa);
    errdefer self.base.deinit();
    self.string_value = try gpa.dupe(u8, value);
    return self;
}

pub fn destroy(self: *NBTTagString) void {
    if (self.string_value) |s| self.base.gpa.free(s);
    self.base.freeKey();
    self.base.gpa.destroy(self);
}

/// java: NBTTagString.writeTagContents(Ljava/io/DataOutput;)V
pub fn writeTagContents(self: *NBTTagString, w: *std.Io.Writer) NBTBase.WriteError!void {
    try java.string.writeUTF(w, self.string_value.?);
}

/// java: NBTTagString.readTagContents(Ljava/io/DataInput;)V
pub fn readTagContents(self: *NBTTagString, r: *std.Io.Reader) NBTBase.ReadError!void {
    const value = try java.string.readUTF(self.base.gpa, r);
    if (self.string_value) |old| self.base.gpa.free(old);
    self.string_value = value;
}

/// java: NBTTagString.getType()B
pub fn getType(_: *NBTTagString) i8 {
    return 8;
}

/// java: NBTTagString.toString()Ljava/lang/String;
pub fn toString(self: *const NBTTagString, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    return gpa.dupe(u8, self.string_value orelse "null");
}
