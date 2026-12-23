const std = @import("std");

const java = @import("java");

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Container = @import("Container.zig");
const IInventory = @import("IInventory.zig");
const ItemStack = @import("ItemStack.zig");
const Slot = @import("Slot.zig");

const oop = java.oop;

const ContainerChest = @This();

pub const Base = Container;

base: Container,
field_20125_a: IInventory,
field_27282_b: i32,

/// java: ContainerChest.<init>(LIInventory;LIInventory;)V
pub fn init(gpa: std.mem.Allocator, player_inventory: IInventory, chest: IInventory) std.mem.Allocator.Error!*ContainerChest {
    const self = try gpa.create(ContainerChest);
    self.* = .{ .base = .init(gpa), .field_20125_a = chest, .field_27282_b = java.int.idiv(chest.getSizeInventory(), 9) };
    self.base.kind = .chest;
    const offset = (self.field_27282_b -% 4) *% 18;

    var row: i32 = 0;
    while (row < self.field_27282_b) : (row += 1) {
        var col: i32 = 0;
        while (col < 9) : (col += 1) {
            self.base.addNewSlot(Slot.init(chest, col +% row *% 9, 8 + col * 18, 18 +% row *% 18));
        }
    }

    for (0..3) |r_| {
        for (0..9) |c_| {
            const r: i32 = @intCast(r_);
            const c: i32 = @intCast(c_);
            self.base.addNewSlot(Slot.init(player_inventory, c + r * 9 + 9, 8 + c * 18, 103 + r * 18 +% offset));
        }
    }

    for (0..9) |c_| {
        const c: i32 = @intCast(c_);
        self.base.addNewSlot(Slot.init(player_inventory, c, 8 + c * 18, 161 +% offset));
    }

    return self;
}

/// java: ContainerChest.isUsableByPlayer(LEntityPlayer;)Z
pub fn isUsableByPlayer(self: *ContainerChest, player: *EntityPlayer) bool {
    return self.field_20125_a.canInteractWith(player);
}

/// java: ContainerChest.getStackInSlot(I)LItemStack;
pub fn getStackInSlot(self: *ContainerChest, index: i32) ?ItemStack {
    var result: ?ItemStack = null;
    const slot = self.base.slots.items[@intCast(index)];
    if (slot.getHasStack()) {
        const stack = slot.getStack().?;
        result = stack.copy();
        if (index < self.field_27282_b *% 9) {
            self.base.func_28125_a(stack, self.field_27282_b *% 9, @intCast(self.base.slots.items.len), true);
        } else {
            self.base.func_28125_a(stack, 0, self.field_27282_b *% 9, false);
        }

        if (stack.stack_size == 0) {
            slot.putStack(null);
        } else {
            slot.onSlotChanged();
        }
    }

    return result;
}
