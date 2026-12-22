const std = @import("std");

const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const TileEntity = @import("TileEntity.zig");

const TileEntityRecordPlayer = @This();

pub const Base = TileEntity;

base: TileEntity,
record: i32 = 0,

/// java: TileEntityRecordPlayer.<init>()V
pub fn init(gpa: std.mem.Allocator) std.mem.Allocator.Error!*TileEntityRecordPlayer {
    const self = try gpa.create(TileEntityRecordPlayer);
    self.* = .{ .base = .init() };
    self.base.kind = .record_player;
    return self;
}

/// java: TileEntityRecordPlayer.readFromNBT(LNBTTagCompound;)V
pub fn readFromNBT(self: *TileEntityRecordPlayer, var1: *NBTTagCompound) void {
    self.base.readFromNBT(var1);
    self.record = var1.getInteger("Record");
}

/// java: TileEntityRecordPlayer.writeToNBT(LNBTTagCompound;)V
pub fn writeToNBT(self: *TileEntityRecordPlayer, var1: *NBTTagCompound) void {
    self.base.writeToNBT(var1);
    if (self.record > 0) {
        var1.setInteger("Record", self.record) catch @panic("OOM");
    }
}
