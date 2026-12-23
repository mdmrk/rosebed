const EntityPlayer = @import("../entity/EntityPlayer.zig");
const IInventory = @import("IInventory.zig");
const ItemStack = @import("ItemStack.zig");

const InventoryLargeChest = @This();

name: []const u8,
// Null like a Java reference to a missing tile entity, which only fails once it is used.
upper_chest: ?IInventory,
lower_chest: ?IInventory,

/// java: InventoryLargeChest.<init>(Ljava/lang/String;LIInventory;LIInventory;)V
pub fn init(name: []const u8, upper: ?IInventory, lower: ?IInventory) InventoryLargeChest {
    return .{ .name = name, .upper_chest = upper, .lower_chest = lower };
}

/// java: InventoryLargeChest.getSizeInventory()I
pub fn getSizeInventory(self: *InventoryLargeChest) i32 {
    return self.upper_chest.?.getSizeInventory() +% self.lower_chest.?.getSizeInventory();
}

/// java: InventoryLargeChest.getInvName()Ljava/lang/String;
pub fn getInvName(self: *InventoryLargeChest) []const u8 {
    return self.name;
}

/// java: InventoryLargeChest.getStackInSlot(I)LItemStack;
pub fn getStackInSlot(self: *InventoryLargeChest, slot: i32) ?*ItemStack {
    return if (slot >= self.upper_chest.?.getSizeInventory())
        self.lower_chest.?.getStackInSlot(slot -% self.upper_chest.?.getSizeInventory())
    else
        self.upper_chest.?.getStackInSlot(slot);
}

/// java: InventoryLargeChest.decrStackSize(II)LItemStack;
pub fn decrStackSize(self: *InventoryLargeChest, slot: i32, amount: i32) ?*ItemStack {
    return if (slot >= self.upper_chest.?.getSizeInventory())
        self.lower_chest.?.decrStackSize(slot -% self.upper_chest.?.getSizeInventory(), amount)
    else
        self.upper_chest.?.decrStackSize(slot, amount);
}

/// java: InventoryLargeChest.setInventorySlotContents(ILItemStack;)V
pub fn setInventorySlotContents(self: *InventoryLargeChest, slot: i32, stack: ?*ItemStack) void {
    if (slot >= self.upper_chest.?.getSizeInventory()) {
        self.lower_chest.?.setInventorySlotContents(slot -% self.upper_chest.?.getSizeInventory(), stack);
    } else {
        self.upper_chest.?.setInventorySlotContents(slot, stack);
    }
}

/// java: InventoryLargeChest.getInventoryStackLimit()I
pub fn getInventoryStackLimit(self: *InventoryLargeChest) i32 {
    return self.upper_chest.?.getInventoryStackLimit();
}

/// java: InventoryLargeChest.onInventoryChanged()V
pub fn onInventoryChanged(self: *InventoryLargeChest) void {
    self.upper_chest.?.onInventoryChanged();
    self.lower_chest.?.onInventoryChanged();
}

/// java: InventoryLargeChest.canInteractWith(LEntityPlayer;)Z
pub fn canInteractWith(self: *InventoryLargeChest, player: *EntityPlayer) bool {
    return self.upper_chest.?.canInteractWith(player) and self.lower_chest.?.canInteractWith(player);
}
