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

/// java: ItemMapBase.func_28019_b()Z (server only)
pub fn func_28019_b(_: *ItemMapBase) bool {
    return true;
}

/// java: ItemMapBase.func_28022_b(LItemStack;LWorld;LEntityPlayer;)LPacket;
pub fn func_28022_b(_: *ItemMapBase, _: *ItemStack, _: *World, _: *EntityPlayer) ?*Packet {
    return null;
}
