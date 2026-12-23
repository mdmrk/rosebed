const ItemStack = @import("../item/ItemStack.zig");
const InventoryPlayer = @This();

// TODO(port: InventoryPlayer): only the slots and what the maps ask.
main_inventory: [36]?*ItemStack = @splat(null),
armor_inventory: [4]?*ItemStack = @splat(null),
current_item: i32 = 0,

// TODO(port: InventoryPlayer)
pub fn getCurrentItem(self: *const InventoryPlayer) ?*ItemStack {
    return if (self.current_item < 9 and self.current_item >= 0) self.main_inventory[@intCast(self.current_item)] else null;
}

pub fn func_28018_c(self: *const InventoryPlayer, stack: *const ItemStack) bool {
    for (self.armor_inventory) |slot| {
        if (slot != null and slot.?.isStackEqual(stack)) return true;
    }
    for (self.main_inventory) |slot| {
        if (slot != null and slot.?.isStackEqual(stack)) return true;
    }
    return false;
}

// TODO(port: InventoryPlayer)
pub fn setInventorySlotContents(self: *InventoryPlayer, slot: i32, stack: ?*ItemStack) void {
    if (slot >= 36) {
        self.armor_inventory[@intCast(slot - 36)] = stack;
    } else {
        self.main_inventory[@intCast(slot)] = stack;
    }
}

// TODO(port: InventoryPlayer)
pub fn consumeInventoryItem(_: *InventoryPlayer, _: i32) bool {
    @panic("TODO(port: InventoryPlayer)");
}

pub fn getCurrentEquippedItem(_: *InventoryPlayer) ?*ItemStack {
    @panic("TODO(port: client-10)");
}

// TODO(port: InventoryPlayer)
pub fn addItemStackToInventory(_: *InventoryPlayer, _: *ItemStack) bool {
    @panic("TODO(port: InventoryPlayer)");
}
