const client = @import("mc_options").side == .client;

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Packet = @import("../net/Packet.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemMapBase = @This();

pub const Base = Item;

base: Item,

/// java: ItemMapBase.<init>(I)V
pub fn init(self: *ItemMapBase, id: i32) void {
    self.base.init(.map_base, id);
}

// The server's Item.func_28019_b is the slot the client calls shouldRotateAroundWhenRendering;
// only the server overrides it here.
/// java: ItemMapBase.func_28019_b()Z
pub fn shouldRotateAroundWhenRendering(_: *ItemMapBase) bool {
    return !client;
}

/// java: ItemMapBase.func_28022_b(LItemStack;LWorld;LEntityPlayer;)LPacket;
pub fn func_28022_b(_: *ItemMapBase, _: *ItemStack, _: *World, _: *EntityPlayer) ?*Packet {
    return null;
}
