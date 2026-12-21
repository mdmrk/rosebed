const std = @import("std");

const java = @import("java");

const NBTBase = @import("NBTBase.zig");

const NBTTagDouble = @This();

pub const Base = NBTBase;

base: NBTBase,
double_value: f64 = 0,

/// java: NBTTagDouble.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*NBTTagDouble {
    const self = try gpa.create(NBTTagDouble);
    self.* = .{ .base = .init(gpa, .double) };
    return self;
}

/// java: NBTTagDouble.<init>(D)V
pub fn initValue(gpa: std.mem.Allocator, value: f64) std.mem.Allocator.Error!*NBTTagDouble {
    const self = try init(gpa);
    self.double_value = value;
    return self;
}

pub fn destroy(self: *NBTTagDouble) void {
    self.base.freeKey();
    self.base.gpa.destroy(self);
}

/// java: NBTTagDouble.writeTagContents(Ljava/io/DataOutput;)V
pub fn writeTagContents(self: *NBTTagDouble, w: *std.Io.Writer) NBTBase.WriteError!void {
    // Double.doubleToLongBits collapses every NaN to the canonical one.
    const bits: u64 = if (std.math.isNan(self.double_value)) 0x7ff8000000000000 else @bitCast(self.double_value);
    try w.writeInt(u64, bits, .big);
}

/// java: NBTTagDouble.readTagContents(Ljava/io/DataInput;)V
pub fn readTagContents(self: *NBTTagDouble, r: *std.Io.Reader) NBTBase.ReadError!void {
    self.double_value = @bitCast(try r.takeInt(u64, .big));
}

/// java: NBTTagDouble.getType()B
pub fn getType(_: *NBTTagDouble) i8 {
    return 6;
}

/// java: NBTTagDouble.toString()Ljava/lang/String;
pub fn toString(self: *const NBTTagDouble, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    return java.FloatingDecimal.toString(gpa, self.double_value);
}
