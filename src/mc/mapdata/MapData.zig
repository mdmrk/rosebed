const EntityPlayer = @import("../entity/EntityPlayer.zig");
const ItemStack = @import("../item/ItemStack.zig");
const World = @import("../world/World.zig");

const MapData = @This();

name: []const u8,
center_x: i32 = 0,
center_z: i32 = 0,
scale: i8 = 3,
world_type: i8 = 0,
update_count: i32 = 0,
colors: [16384]i8 = @splat(0),

pub fn init(_: []const u8) *MapData {
    @panic("TODO(port: mapdata)");
}

pub fn markDirty(_: *MapData) void {
    @panic("TODO(port: mapdata)");
}

pub fn func_28170_a(_: *MapData, _: i32, _: i32, _: i32) void {
    @panic("TODO(port: mapdata)");
}

pub fn func_28169_a(_: *MapData, _: *EntityPlayer, _: *ItemStack) void {
    @panic("TODO(port: mapdata)");
}

pub fn func_28154_a(_: *MapData, _: *ItemStack, _: *World, _: *EntityPlayer) ?[]u8 {
    @panic("TODO(port: mapdata)");
}
