const StatBase = @import("../stats/StatBase.zig");

const EntityPlayer = @This();

// TODO(port: EntityPlayer): only what Block reads so far.
placeholder: u8 = 0,

pub fn canHarvestBlock(_: *EntityPlayer, _: anytype) bool {
    @panic("TODO(port: EntityPlayer)");
}

pub fn getCurrentPlayerStrVsBlock(_: *EntityPlayer, _: anytype) f32 {
    @panic("TODO(port: EntityPlayer)");
}

pub fn addStat(_: *EntityPlayer, _: ?*StatBase, _: i32) void {
    @panic("TODO(port: EntityPlayer)");
}
