const std = @import("std");

const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const TileEntity = @import("TileEntity.zig");

const TileEntityFurnace = @This();

pub const Base = TileEntity;

base: TileEntity,

// TODO(port: blocks-9) only what TileEntity dispatches to.
pub fn init(_: std.mem.Allocator) std.mem.Allocator.Error!*TileEntityFurnace {
    @panic("TODO(port: blocks-9)");
}

pub fn readFromNBT(_: *TileEntityFurnace, _: *NBTTagCompound) void {
    @panic("TODO(port: blocks-9)");
}

pub fn writeToNBT(_: *TileEntityFurnace, _: *NBTTagCompound) void {
    @panic("TODO(port: blocks-9)");
}

pub fn updateEntity(_: *TileEntityFurnace) void {
    @panic("TODO(port: blocks-9)");
}
