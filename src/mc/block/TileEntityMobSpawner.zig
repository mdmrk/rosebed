const std = @import("std");

const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const TileEntity = @import("TileEntity.zig");

const TileEntityMobSpawner = @This();

pub const Base = TileEntity;

base: TileEntity,

// TODO(port: blocks-9b) only what TileEntity dispatches to.
pub fn init(_: std.mem.Allocator) std.mem.Allocator.Error!*TileEntityMobSpawner {
    @panic("TODO(port: blocks-9b)");
}

pub fn readFromNBT(_: *TileEntityMobSpawner, _: *NBTTagCompound) void {
    @panic("TODO(port: blocks-9b)");
}

pub fn writeToNBT(_: *TileEntityMobSpawner, _: *NBTTagCompound) void {
    @panic("TODO(port: blocks-9b)");
}

pub fn updateEntity(_: *TileEntityMobSpawner) void {
    @panic("TODO(port: blocks-9b)");
}
