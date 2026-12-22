const EntityLiving = @import("EntityLiving.zig");
const ItemStack = @import("../item/ItemStack.zig");
const StatBase = @import("../stats/StatBase.zig");

const EntityPlayer = @This();

pub const Base = EntityLiving;

// TODO(port: EntityPlayer): only what Block reads so far.
base: EntityLiving = .{},

pub fn canHarvestBlock(_: *EntityPlayer, _: anytype) bool {
    @panic("TODO(port: EntityPlayer)");
}

pub fn getCurrentPlayerStrVsBlock(_: *EntityPlayer, _: anytype) f32 {
    @panic("TODO(port: EntityPlayer)");
}

pub fn addStat(_: *EntityPlayer, _: ?*StatBase, _: i32) void {
    @panic("TODO(port: EntityPlayer)");
}

pub fn displayWorkbenchGUI(_: *EntityPlayer, _: i32, _: i32, _: i32) void {
    @panic("TODO(port: BlockWorkbench)");
}

pub fn heal(_: *EntityPlayer, _: i32) void {
    @panic("TODO(port: Entity)");
}

pub fn getHealth(_: *EntityPlayer) f32 {
    @panic("TODO(port: Entity)");
}

pub fn getCurrentEquippedItem(_: *EntityPlayer) ?*ItemStack {
    @panic("TODO(port: EntityPlayer)");
}
