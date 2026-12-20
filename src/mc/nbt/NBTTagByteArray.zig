const std = @import("std");

const NBTBase = @import("NBTBase.zig");

const NBTTagByteArray = @This();

pub const Base = NBTBase;

base: NBTBase,
// Java shares the array with whoever passed it (chunks hand their live arrays to the tag and
// take them back from it), so the tag only frees what readTagContents allocated.
byte_array: ?[]i8 = null,
owns_array: bool = false,

/// java: NBTTagByteArray.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*NBTTagByteArray {
    const self = try gpa.create(NBTTagByteArray);
    self.* = .{ .base = .init(gpa, .byte_array) };
    return self;
}

/// java: NBTTagByteArray.<init>([B)V
pub fn initValue(gpa: std.mem.Allocator, value: []i8) std.mem.Allocator.Error!*NBTTagByteArray {
    const self = try init(gpa);
    self.byte_array = value;
    return self;
}

pub fn destroy(self: *NBTTagByteArray) void {
    if (self.owns_array) self.base.gpa.free(self.byte_array.?);
    self.base.freeKey();
    self.base.gpa.destroy(self);
}

/// java: NBTTagByteArray.writeTagContents(Ljava/io/DataOutput;)V
pub fn writeTagContents(self: *NBTTagByteArray, w: *std.Io.Writer) NBTBase.WriteError!void {
    const bytes = self.byte_array.?;
    try w.writeInt(i32, @intCast(bytes.len), .big);
    try w.writeAll(std.mem.sliceAsBytes(bytes));
}

/// java: NBTTagByteArray.readTagContents(Ljava/io/DataInput;)V
pub fn readTagContents(self: *NBTTagByteArray, r: *std.Io.Reader) NBTBase.ReadError!void {
    const length = try r.takeInt(i32, .big);
    if (length < 0) return error.NegativeArraySize;
    const bytes = try self.base.gpa.alloc(i8, @intCast(length));
    if (self.owns_array) self.base.gpa.free(self.byte_array.?);
    self.byte_array = bytes;
    self.owns_array = true;
    try r.readSliceAll(std.mem.sliceAsBytes(bytes));
}

/// java: NBTTagByteArray.getType()B
pub fn getType(_: *NBTTagByteArray) i8 {
    return 7;
}

/// java: NBTTagByteArray.toString()Ljava/lang/String;
pub fn toString(self: *const NBTTagByteArray, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    return std.fmt.allocPrint(gpa, "[{d} bytes]", .{self.byte_array.?.len});
}
