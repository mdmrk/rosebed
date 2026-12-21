const std = @import("std");

const java = @import("java");

const NBTBase = @import("NBTBase.zig");

const NBTTagFloat = @This();

pub const Base = NBTBase;

base: NBTBase,
float_value: f32 = 0,

/// java: NBTTagFloat.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*NBTTagFloat {
    const self = try gpa.create(NBTTagFloat);
    self.* = .{ .base = .init(gpa, .float) };
    return self;
}

/// java: NBTTagFloat.<init>(F)V
pub fn initValue(gpa: std.mem.Allocator, value: f32) std.mem.Allocator.Error!*NBTTagFloat {
    const self = try init(gpa);
    self.float_value = value;
    return self;
}

pub fn destroy(self: *NBTTagFloat) void {
    self.base.freeKey();
    self.base.gpa.destroy(self);
}

/// java: NBTTagFloat.writeTagContents(Ljava/io/DataOutput;)V
pub fn writeTagContents(self: *NBTTagFloat, w: *std.Io.Writer) NBTBase.WriteError!void {
    // Float.floatToIntBits collapses every NaN to the canonical one.
    const bits: u32 = if (std.math.isNan(self.float_value)) 0x7fc00000 else @bitCast(self.float_value);
    try w.writeInt(u32, bits, .big);
}

/// java: NBTTagFloat.readTagContents(Ljava/io/DataInput;)V
pub fn readTagContents(self: *NBTTagFloat, r: *std.Io.Reader) NBTBase.ReadError!void {
    self.float_value = @bitCast(try r.takeInt(u32, .big));
}

/// java: NBTTagFloat.getType()B
pub fn getType(_: *NBTTagFloat) i8 {
    return 5;
}

/// java: NBTTagFloat.toString()Ljava/lang/String;
pub fn toString(self: *const NBTTagFloat, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    return java.FloatingDecimal.toString(gpa, self.float_value);
}
