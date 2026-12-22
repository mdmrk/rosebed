const std = @import("std");

const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const Packet = @import("../net/Packet.zig");
const TileEntity = @import("TileEntity.zig");

const TileEntitySign = @This();

pub const Base = TileEntity;

base: TileEntity,

// TODO(port: blocks-9b) only what TileEntity dispatches to.
pub fn init(_: std.mem.Allocator) std.mem.Allocator.Error!*TileEntitySign {
    @panic("TODO(port: blocks-9b)");
}

pub fn readFromNBT(_: *TileEntitySign, _: *NBTTagCompound) void {
    @panic("TODO(port: blocks-9b)");
}

pub fn writeToNBT(_: *TileEntitySign, _: *NBTTagCompound) void {
    @panic("TODO(port: blocks-9b)");
}

pub fn getDescriptionPacket(_: *TileEntitySign) ?*Packet {
    @panic("TODO(port: blocks-9b)");
}
