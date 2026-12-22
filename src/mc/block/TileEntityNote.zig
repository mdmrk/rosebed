const std = @import("std");

const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const TileEntity = @import("TileEntity.zig");

const TileEntityNote = @This();

pub const Base = TileEntity;

base: TileEntity,

// TODO(port: blocks-9b) only what TileEntity dispatches to.
pub fn init(_: std.mem.Allocator) std.mem.Allocator.Error!*TileEntityNote {
    @panic("TODO(port: blocks-9b)");
}

pub fn readFromNBT(_: *TileEntityNote, _: *NBTTagCompound) void {
    @panic("TODO(port: blocks-9b)");
}

pub fn writeToNBT(_: *TileEntityNote, _: *NBTTagCompound) void {
    @panic("TODO(port: blocks-9b)");
}
