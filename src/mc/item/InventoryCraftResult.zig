const EntityPlayer = @import("../entity/EntityPlayer.zig");
const ItemStack = @import("ItemStack.zig");

const InventoryCraftResult = @This();

stack_result: [1]?*ItemStack = @splat(null),

/// java: InventoryCraftResult.<init>()V
pub fn init() InventoryCraftResult {
    return .{};
}

/// java: InventoryCraftResult.getSizeInventory()I
pub fn getSizeInventory(_: *InventoryCraftResult) i32 {
    return 1;
}

/// java: InventoryCraftResult.getStackInSlot(I)LItemStack;
pub fn getStackInSlot(self: *InventoryCraftResult, slot: i32) ?*ItemStack {
    return self.stack_result[@intCast(slot)];
}

/// java: InventoryCraftResult.getInvName()Ljava/lang/String;
pub fn getInvName(_: *InventoryCraftResult) []const u8 {
    return "Result";
}

/// java: InventoryCraftResult.decrStackSize(II)LItemStack;
pub fn decrStackSize(self: *InventoryCraftResult, slot: i32, _: i32) ?*ItemStack {
    const held = &self.stack_result[@intCast(slot)];
    if (held.*) |stack| {
        held.* = null;
        return stack;
    } else {
        return null;
    }
}

/// java: InventoryCraftResult.setInventorySlotContents(ILItemStack;)V
pub fn setInventorySlotContents(self: *InventoryCraftResult, slot: i32, stack: ?*ItemStack) void {
    self.stack_result[@intCast(slot)] = stack;
}

/// java: InventoryCraftResult.getInventoryStackLimit()I
pub fn getInventoryStackLimit(_: *InventoryCraftResult) i32 {
    return 64;
}

/// java: InventoryCraftResult.onInventoryChanged()V
pub fn onInventoryChanged(_: *InventoryCraftResult) void {}

/// java: InventoryCraftResult.canInteractWith(LEntityPlayer;)Z
pub fn canInteractWith(_: *InventoryCraftResult, _: *EntityPlayer) bool {
    return true;
}
