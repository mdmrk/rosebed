const std = @import("std");

const java = @import("java");

const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const Packet = @import("../net/Packet.zig");
const Packet130UpdateSign = @import("../net/Packet130UpdateSign.zig");
const TileEntity = @import("TileEntity.zig");

const TileEntitySign = @This();

pub const Base = TileEntity;

base: TileEntity,
// Stands in for the garbage collector: lines read from NBT are copied with it and never freed.
gpa: std.mem.Allocator,
sign_text: [4][]const u8 = .{ "", "", "", "" },
line_being_edited: i32 = -1,
// The client calls it field_25062_c.
is_editable: bool = true,

/// java: TileEntitySign.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*TileEntitySign {
    const self = try gpa.create(TileEntitySign);
    self.* = .{ .base = .init(), .gpa = gpa };
    self.base.kind = .sign;
    return self;
}

/// java: TileEntitySign.writeToNBT(LNBTTagCompound;)V
pub fn writeToNBT(self: *TileEntitySign, var1: *NBTTagCompound) void {
    self.base.writeToNBT(var1);
    var1.setString("Text1", self.sign_text[0]) catch @panic("OOM");
    var1.setString("Text2", self.sign_text[1]) catch @panic("OOM");
    var1.setString("Text3", self.sign_text[2]) catch @panic("OOM");
    var1.setString("Text4", self.sign_text[3]) catch @panic("OOM");
}

/// java: TileEntitySign.readFromNBT(LNBTTagCompound;)V
pub fn readFromNBT(self: *TileEntitySign, var1: *NBTTagCompound) void {
    self.is_editable = false;
    self.base.readFromNBT(var1);

    const keys = [4][]const u8{ "Text1", "Text2", "Text3", "Text4" };
    for (0..4) |var2| {
        const text = var1.getString(keys[var2]);
        self.sign_text[var2] = if (java.string.length(text) > 15)
            substring15(self.gpa, text)
        else
            self.gpa.dupe(u8, text) catch @panic("OOM");
    }
}

// substring(0, 15) counts UTF-16 units, so it may leave half of a surrogate pair.
fn substring15(gpa: std.mem.Allocator, text: []const u8) []const u8 {
    var units: [15]u16 = undefined;
    var it: java.string.Utf16Iterator = .{ .bytes = text };
    for (&units) |*unit| unit.* = std.mem.nativeToLittle(u16, it.next().?);
    return std.unicode.wtf16LeToWtf8Alloc(gpa, &units) catch @panic("OOM");
}

/// java: TileEntitySign.getDescriptionPacket()LPacket; (server only)
pub fn getDescriptionPacket(self: *TileEntitySign) ?*Packet {
    var var1: [4][]const u8 = undefined;

    for (0..4) |var2| {
        var1[var2] = self.sign_text[var2];
    }

    const packet = Packet130UpdateSign.initSign(self.gpa, self.base.x_coord, self.base.y_coord, self.base.z_coord, var1) catch @panic("OOM");
    return &packet.base;
}

/// java: TileEntitySign.getIsEditAble()Z (server only)
pub fn getIsEditAble(self: *const TileEntitySign) bool {
    return self.is_editable;
}

/// java: TileEntitySign.func_32001_a(Z)V (server only)
pub fn setEditable(self: *TileEntitySign, var1: bool) void {
    self.is_editable = var1;
}
