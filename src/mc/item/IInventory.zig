const ItemStack = @import("ItemStack.zig");

// TODO(port: EntityPlayer)
const EntityPlayer = opaque {};

const IInventory = @This();

ptr: *anyopaque,
vtable: *const VTable,

pub const VTable = struct {
    getSizeInventory: *const fn (*anyopaque) i32,
    getStackInSlot: *const fn (*anyopaque, i32) ?*ItemStack,
    decrStackSize: *const fn (*anyopaque, i32, i32) ?*ItemStack,
    setInventorySlotContents: *const fn (*anyopaque, i32, ?*ItemStack) void,
    getInvName: *const fn (*anyopaque) []const u8,
    getInventoryStackLimit: *const fn (*anyopaque) i32,
    onInventoryChanged: *const fn (*anyopaque) void,
    canInteractWith: *const fn (*anyopaque, *EntityPlayer) bool,
};

pub fn from(comptime T: type, impl: *T) IInventory {
    const gen = struct {
        fn call_getSizeInventory(p: *anyopaque) i32 {
            return T.getSizeInventory(@ptrCast(@alignCast(p)));
        }
        fn call_getStackInSlot(p: *anyopaque, slot: i32) ?*ItemStack {
            return T.getStackInSlot(@ptrCast(@alignCast(p)), slot);
        }
        fn call_decrStackSize(p: *anyopaque, slot: i32, amount: i32) ?*ItemStack {
            return T.decrStackSize(@ptrCast(@alignCast(p)), slot, amount);
        }
        fn call_setInventorySlotContents(p: *anyopaque, slot: i32, stack: ?*ItemStack) void {
            T.setInventorySlotContents(@ptrCast(@alignCast(p)), slot, stack);
        }
        fn call_getInvName(p: *anyopaque) []const u8 {
            return T.getInvName(@ptrCast(@alignCast(p)));
        }
        fn call_getInventoryStackLimit(p: *anyopaque) i32 {
            return T.getInventoryStackLimit(@ptrCast(@alignCast(p)));
        }
        fn call_onInventoryChanged(p: *anyopaque) void {
            T.onInventoryChanged(@ptrCast(@alignCast(p)));
        }
        fn call_canInteractWith(p: *anyopaque, player: *EntityPlayer) bool {
            return T.canInteractWith(@ptrCast(@alignCast(p)), player);
        }
        const vtable: VTable = .{
            .getSizeInventory = call_getSizeInventory,
            .getStackInSlot = call_getStackInSlot,
            .decrStackSize = call_decrStackSize,
            .setInventorySlotContents = call_setInventorySlotContents,
            .getInvName = call_getInvName,
            .getInventoryStackLimit = call_getInventoryStackLimit,
            .onInventoryChanged = call_onInventoryChanged,
            .canInteractWith = call_canInteractWith,
        };
    };
    return .{ .ptr = impl, .vtable = &gen.vtable };
}

/// java: IInventory.getSizeInventory()I
pub fn getSizeInventory(self: IInventory) i32 {
    return self.vtable.getSizeInventory(self.ptr);
}

/// java: IInventory.getStackInSlot(I)LItemStack;
pub fn getStackInSlot(self: IInventory, slot: i32) ?*ItemStack {
    return self.vtable.getStackInSlot(self.ptr, slot);
}

/// java: IInventory.decrStackSize(II)LItemStack;
pub fn decrStackSize(self: IInventory, slot: i32, amount: i32) ?*ItemStack {
    return self.vtable.decrStackSize(self.ptr, slot, amount);
}

/// java: IInventory.setInventorySlotContents(ILItemStack;)V
pub fn setInventorySlotContents(self: IInventory, slot: i32, stack: ?*ItemStack) void {
    self.vtable.setInventorySlotContents(self.ptr, slot, stack);
}

/// java: IInventory.getInvName()Ljava/lang/String;
pub fn getInvName(self: IInventory) []const u8 {
    return self.vtable.getInvName(self.ptr);
}

/// java: IInventory.getInventoryStackLimit()I
pub fn getInventoryStackLimit(self: IInventory) i32 {
    return self.vtable.getInventoryStackLimit(self.ptr);
}

/// java: IInventory.onInventoryChanged()V
pub fn onInventoryChanged(self: IInventory) void {
    self.vtable.onInventoryChanged(self.ptr);
}

/// java: IInventory.canInteractWith(LEntityPlayer;)Z
pub fn canInteractWith(self: IInventory, player: *EntityPlayer) bool {
    return self.vtable.canInteractWith(self.ptr, player);
}
