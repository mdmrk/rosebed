const ItemStack = @import("../item/ItemStack.zig");
const InventoryPlayer = @This();

// TODO(port: InventoryPlayer)
pub fn consumeInventoryItem(_: *InventoryPlayer, _: i32) bool {
    @panic("TODO(port: InventoryPlayer)");
}

pub fn getCurrentEquippedItem(_: *InventoryPlayer) ?*ItemStack {
    @panic("TODO(port: client-10)");
}
