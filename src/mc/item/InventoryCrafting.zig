const std = @import("std");

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const IInventory = @import("IInventory.zig");
const ItemStack = @import("ItemStack.zig");

const InventoryCrafting = @This();

// TODO(port: containers)
pub const Container = struct {
    on_craft_matrix_changed: *const fn (*Container, IInventory) void,

    pub fn onCraftMatrixChanged(self: *Container, inventory: IInventory) void {
        self.on_craft_matrix_changed(self, inventory);
    }
};

gpa: std.mem.Allocator,
stack_list: []?*ItemStack,
width: i32,
event_handler: *Container,

/// java: InventoryCrafting.<init>(LContainer;II)V
pub fn init(gpa: std.mem.Allocator, container: *Container, width: i32, height: i32) std.mem.Allocator.Error!*InventoryCrafting {
    const size = width *% height;
    const self = try gpa.create(InventoryCrafting);
    errdefer gpa.destroy(self);
    const stacks = try gpa.alloc(?*ItemStack, @intCast(size));
    @memset(stacks, null);
    self.* = .{ .gpa = gpa, .stack_list = stacks, .event_handler = container, .width = width };
    return self;
}

/// java: InventoryCrafting.getSizeInventory()I
pub fn getSizeInventory(self: *InventoryCrafting) i32 {
    return @intCast(self.stack_list.len);
}

/// java: InventoryCrafting.getStackInSlot(I)LItemStack;
pub fn getStackInSlot(self: *InventoryCrafting, slot: i32) ?*ItemStack {
    return if (slot >= self.getSizeInventory()) null else self.stack_list[@intCast(slot)];
}

// Server name: func_21084_a.
/// java: InventoryCrafting.func_21103_b(II)LItemStack;
pub fn func_21103_b(self: *InventoryCrafting, x: i32, y: i32) ?*ItemStack {
    if (x >= 0 and x < self.width) {
        const slot = x +% y *% self.width;
        return self.getStackInSlot(slot);
    } else {
        return null;
    }
}

/// java: InventoryCrafting.getInvName()Ljava/lang/String;
pub fn getInvName(_: *InventoryCrafting) []const u8 {
    return "Crafting";
}

/// java: InventoryCrafting.decrStackSize(II)LItemStack;
pub fn decrStackSize(self: *InventoryCrafting, slot: i32, amount: i32) ?*ItemStack {
    const held = &self.stack_list[@intCast(slot)];
    if (held.*) |stack| {
        if (stack.stack_size <= amount) {
            held.* = null;
            self.event_handler.onCraftMatrixChanged(IInventory.from(InventoryCrafting, self));
            return stack;
        } else {
            const split = self.gpa.create(ItemStack) catch @panic("OOM");
            split.* = stack.splitStack(amount);
            if (stack.stack_size == 0) {
                held.* = null;
            }

            self.event_handler.onCraftMatrixChanged(IInventory.from(InventoryCrafting, self));
            return split;
        }
    } else {
        return null;
    }
}

/// java: InventoryCrafting.setInventorySlotContents(ILItemStack;)V
pub fn setInventorySlotContents(self: *InventoryCrafting, slot: i32, stack: ?*ItemStack) void {
    self.stack_list[@intCast(slot)] = stack;
    self.event_handler.onCraftMatrixChanged(IInventory.from(InventoryCrafting, self));
}

/// java: InventoryCrafting.getInventoryStackLimit()I
pub fn getInventoryStackLimit(_: *InventoryCrafting) i32 {
    return 64;
}

/// java: InventoryCrafting.onInventoryChanged()V
pub fn onInventoryChanged(_: *InventoryCrafting) void {}

/// java: InventoryCrafting.canInteractWith(LEntityPlayer;)Z
pub fn canInteractWith(_: *InventoryCrafting, _: *EntityPlayer) bool {
    return true;
}
