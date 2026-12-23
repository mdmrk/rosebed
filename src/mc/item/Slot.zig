const java = @import("java");

const IInventory = @import("IInventory.zig");
const ItemStack = @import("ItemStack.zig");

const oop = java.oop;

const Slot = @This();

pub const Kind = enum {
    slot,
    armor,
    crafting,
    furnace,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .slot => Slot,
            .armor => @import("SlotArmor.zig"),
            .crafting => @import("SlotCrafting.zig"),
            .furnace => @import("SlotFurnace.zig"),
        };
    }
};

kind: Kind = .slot,
slot_index: i32,
inventory: IInventory,
slot_number: i32 = 0,
x_display_position: i32,
y_display_position: i32,

/// java: Slot.<init>(LIInventory;III)V
pub fn init(inventory: IInventory, slot_index: i32, x: i32, y: i32) Slot {
    return .{ .inventory = inventory, .slot_index = slot_index, .x_display_position = x, .y_display_position = y };
}

/// java: Slot.onPickupFromSlot(LItemStack;)V
pub fn onPickupFromSlot(self: *Slot, _: *ItemStack) void {
    self.onSlotChanged();
}

/// java: Slot.isItemValid(LItemStack;)Z
pub fn isItemValid(_: *Slot, _: *ItemStack) bool {
    return true;
}

/// java: Slot.getStack()LItemStack;
pub fn getStack(self: *Slot) ?*ItemStack {
    return self.inventory.getStackInSlot(self.slot_index);
}

// Server name: func_27006_b.
/// java: Slot.getHasStack()Z
pub fn getHasStack(self: *Slot) bool {
    return self.getStack() != null;
}

/// java: Slot.putStack(LItemStack;)V
pub fn putStack(self: *Slot, stack: ?*ItemStack) void {
    self.inventory.setInventorySlotContents(self.slot_index, stack);
    self.onSlotChanged();
}

/// java: Slot.onSlotChanged()V
pub fn onSlotChanged(self: *Slot) void {
    self.inventory.onInventoryChanged();
}

/// java: Slot.getSlotStackLimit()I
pub fn getSlotStackLimit(self: *Slot) i32 {
    return self.inventory.getInventoryStackLimit();
}

/// java: Slot.getBackgroundIconIndex()I
pub fn getBackgroundIconIndex(_: *Slot) i32 {
    return -1;
}

/// java: Slot.decrStackSize(I)LItemStack;
pub fn decrStackSize(self: *Slot, amount: i32) ?*ItemStack {
    return self.inventory.decrStackSize(self.slot_index, amount);
}

/// java: Slot.isHere(LIInventory;I)Z
pub fn isHere(self: *const Slot, inventory: IInventory, slot_index: i32) bool {
    return inventory.ptr == self.inventory.ptr and inventory.vtable == self.inventory.vtable and slot_index == self.slot_index;
}
