const std = @import("std");

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const ItemStack = @import("ItemStack.zig");

const InventoryBasic = @This();

// TODO(port: render-1)
pub const IInvBasic = struct {
    ptr: *anyopaque,
    func_20134_a: *const fn (*anyopaque, *InventoryBasic) void,
};

gpa: std.mem.Allocator,
inventory_title: []const u8,
slots_count: i32,
inventory_contents: []?*ItemStack,
field_20073_d: ?std.ArrayList(IInvBasic) = null,

/// java: InventoryBasic.<init>(Ljava/lang/String;I)V
pub fn init(gpa: std.mem.Allocator, title: []const u8, count: i32) std.mem.Allocator.Error!*InventoryBasic {
    const self = try gpa.create(InventoryBasic);
    errdefer gpa.destroy(self);
    const contents = try gpa.alloc(?*ItemStack, @intCast(count));
    @memset(contents, null);
    self.* = .{ .gpa = gpa, .inventory_title = title, .slots_count = count, .inventory_contents = contents };
    return self;
}

/// java: InventoryBasic.getStackInSlot(I)LItemStack;
pub fn getStackInSlot(self: *InventoryBasic, slot: i32) ?*ItemStack {
    return self.inventory_contents[@intCast(slot)];
}

/// java: InventoryBasic.decrStackSize(II)LItemStack;
pub fn decrStackSize(self: *InventoryBasic, slot: i32, amount: i32) ?*ItemStack {
    const held = &self.inventory_contents[@intCast(slot)];
    if (held.*) |stack| {
        if (stack.stack_size <= amount) {
            held.* = null;
            self.onInventoryChanged();
            return stack;
        } else {
            const split = self.gpa.create(ItemStack) catch @panic("OOM");
            split.* = stack.splitStack(amount);
            if (stack.stack_size == 0) {
                held.* = null;
            }

            self.onInventoryChanged();
            return split;
        }
    } else {
        return null;
    }
}

/// java: InventoryBasic.setInventorySlotContents(ILItemStack;)V
pub fn setInventorySlotContents(self: *InventoryBasic, slot: i32, stack: ?*ItemStack) void {
    self.inventory_contents[@intCast(slot)] = stack;
    if (stack) |s| {
        if (s.stack_size > self.getInventoryStackLimit()) {
            s.stack_size = self.getInventoryStackLimit();
        }
    }

    self.onInventoryChanged();
}

/// java: InventoryBasic.getSizeInventory()I
pub fn getSizeInventory(self: *InventoryBasic) i32 {
    return self.slots_count;
}

/// java: InventoryBasic.getInvName()Ljava/lang/String;
pub fn getInvName(self: *InventoryBasic) []const u8 {
    return self.inventory_title;
}

/// java: InventoryBasic.getInventoryStackLimit()I
pub fn getInventoryStackLimit(_: *InventoryBasic) i32 {
    return 64;
}

/// java: InventoryBasic.onInventoryChanged()V
pub fn onInventoryChanged(self: *InventoryBasic) void {
    if (self.field_20073_d != null) {
        var i: usize = 0;
        while (i < self.field_20073_d.?.items.len) : (i += 1) {
            const listener = self.field_20073_d.?.items[i];
            listener.func_20134_a(listener.ptr, self);
        }
    }
}

/// java: InventoryBasic.canInteractWith(LEntityPlayer;)Z
pub fn canInteractWith(_: *InventoryBasic, _: *EntityPlayer) bool {
    return true;
}
