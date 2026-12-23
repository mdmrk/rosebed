const std = @import("std");

const java = @import("java");

const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const InventoryPlayer = @import("../entity/InventoryPlayer.zig");
const ICrafting = @import("ICrafting.zig");
const IInventory = @import("IInventory.zig");
const ItemStack = @import("ItemStack.zig");
const Slot = @import("Slot.zig");

const oop = java.oop;

const Container = @This();

pub const Kind = enum {
    plain,
    chest,
    dispenser,
    furnace,
    player,
    workbench,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => Container,
            .chest => @import("ContainerChest.zig"),
            .dispenser => @import("ContainerDispenser.zig"),
            .furnace => @import("ContainerFurnace.zig"),
            .player => @import("ContainerPlayer.zig"),
            .workbench => @import("ContainerWorkbench.zig"),
        };
    }
};

kind: Kind = .plain,
// Stands in for the garbage collector: slots and stacks made here come from it.
gpa: std.mem.Allocator,
// The copies are owned by the list.
field_20123_d: std.ArrayList(?*ItemStack) = .empty,
slots: std.ArrayList(*Slot) = .empty,
window_id: i32 = 0,
field_20917_a: i16 = 0,
field_20121_g: std.ArrayList(ICrafting) = .empty,
field_20918_b: std.ArrayList(*EntityPlayer) = .empty,
// Stands for the anonymous subclasses of the parity tests.
matrix_changed_hook: ?*const fn (*Container, IInventory) void = null,

/// java: Container.<init>()V
pub fn init(gpa: std.mem.Allocator) Container {
    return .{ .gpa = gpa };
}

pub fn deinit(self: *Container) void {
    for (self.slots.items) |slot| {
        switch (slot.kind) {
            inline else => |k| self.gpa.destroy(oop.cast(k.Type(), slot)),
        }
    }
    for (self.field_20123_d.items) |copy| {
        if (copy) |stack| self.gpa.destroy(stack);
    }
    self.slots.deinit(self.gpa);
    self.field_20123_d.deinit(self.gpa);
    self.field_20121_g.deinit(self.gpa);
    self.field_20918_b.deinit(self.gpa);
}

pub fn newStack(self: *Container, value: ItemStack) *ItemStack {
    const stack = self.gpa.create(ItemStack) catch @panic("OOM");
    stack.* = value;
    return stack;
}

// Stands for the `new Slot...` argument of addSlot.
pub fn addNewSlot(self: *Container, value: anytype) void {
    const slot = self.gpa.create(@TypeOf(value)) catch @panic("OOM");
    slot.* = value;
    self.addSlot(oop.cast(Slot, slot));
}

/// java: Container.addSlot(LSlot;)V
pub fn addSlot(self: *Container, slot: *Slot) void {
    slot.slot_number = @intCast(self.slots.items.len);
    self.slots.append(self.gpa, slot) catch @panic("OOM");
    self.field_20123_d.append(self.gpa, null) catch @panic("OOM");
}

/// java: Container.onCraftGuiOpened(LICrafting;)V (server only)
pub fn onCraftGuiOpened(self: *Container, listener: ICrafting) error{ListenerAlreadyListening}!void {
    for (self.field_20121_g.items) |other| {
        if (other.ptr == listener.ptr) return error.ListenerAlreadyListening;
    }
    self.field_20121_g.append(self.gpa, listener) catch @panic("OOM");
    const items = self.func_28127_b(self.gpa) catch @panic("OOM");
    defer self.gpa.free(items);
    listener.updateCraftingInventory(self, items);
    oop.virtual(Container, "updateCraftingResults", self, .{});
}

/// java: Container.func_28127_b()Ljava/util/List; (server only)
pub fn func_28127_b(self: *Container, gpa: std.mem.Allocator) std.mem.Allocator.Error![]?*ItemStack {
    const list = try gpa.alloc(?*ItemStack, self.slots.items.len);
    for (self.slots.items, list) |slot, *stack| stack.* = slot.getStack();
    return list;
}

/// java: Container.updateCraftingResults()V
pub fn updateCraftingResults(self: *Container) void {
    var i: usize = 0;
    while (i < self.slots.items.len) : (i += 1) {
        const stack = self.slots.items[i].getStack();
        const old = self.field_20123_d.items[i];
        if (!ItemStack.areItemStacksEqual(old, stack)) {
            const copy: ?*ItemStack = if (stack) |s| self.newStack(s.copy()) else null;
            self.field_20123_d.items[i] = copy;
            if (old) |o| self.gpa.destroy(o);

            var j: usize = 0;
            while (j < self.field_20121_g.items.len) : (j += 1) {
                self.field_20121_g.items[j].updateCraftingInventorySlot(self, @intCast(i), copy);
            }
        }
    }
}

/// java: Container.func_20127_a(LIInventory;I)LSlot; (server only)
pub fn func_20127_a(self: *Container, inventory: IInventory, slot_index: i32) ?*Slot {
    for (self.slots.items) |slot| {
        if (slot.isHere(inventory, slot_index)) {
            return slot;
        }
    }
    return null;
}

/// java: Container.getSlot(I)LSlot;
pub fn getSlot(self: *Container, index: i32) *Slot {
    return self.slots.items[@intCast(index)];
}

// The shift click in the subclasses: they return a copy, which the callers only read.
/// java: Container.getStackInSlot(I)LItemStack;
pub fn getStackInSlot(self: *Container, index: i32) ?ItemStack {
    const slot = self.slots.items[@intCast(index)];
    return if (slot.getStack()) |stack| stack.* else null;
}

/// java: Container.func_27280_a(IIZLEntityPlayer;)LItemStack;
pub fn func_27280_a(self: *Container, index: i32, button: i32, shift: bool, player: *EntityPlayer) ?ItemStack {
    var result: ?ItemStack = null;
    if (button == 0 or button == 1) {
        const inventory: *InventoryPlayer = &player.inventory;
        if (index == -999) {
            if (inventory.getItemStack() != null and index == -999) {
                if (button == 0) {
                    player.dropPlayerItem(inventory.getItemStack().?);
                    inventory.setItemStack(null);
                }

                if (button == 1) {
                    player.dropPlayerItem(self.newStack(inventory.getItemStack().?.splitStack(1)));
                    if (inventory.getItemStack().?.stack_size == 0) {
                        inventory.setItemStack(null);
                    }
                }
            }
        } else if (shift) {
            if (oop.virtual(Container, "getStackInSlot", self, .{index})) |moved| {
                const size = moved.stack_size;
                result = moved.copy();
                const slot = self.slots.items[@intCast(index)];
                if (slot.getStack()) |left| {
                    if (left.stack_size < size) {
                        _ = self.func_27280_a(index, button, shift, player);
                    }
                }
            }
        } else {
            const slot = self.slots.items[@intCast(index)];
            slot.onSlotChanged();
            const there = slot.getStack();
            const cursor = inventory.getItemStack();
            if (there) |stack| {
                result = stack.copy();
            }

            if (there) |stack| {
                if (cursor) |held| {
                    if (oop.virtual(Slot, "isItemValid", slot, .{held})) {
                        if (stack.item_id != held.item_id or stack.getHasSubtypes() and stack.getItemDamage() != held.getItemDamage()) {
                            if (held.stack_size <= oop.virtual(Slot, "getSlotStackLimit", slot, .{})) {
                                slot.putStack(held);
                                inventory.setItemStack(stack);
                            }
                        } else {
                            var n: i32 = if (button == 0) held.stack_size else 1;
                            if (n > oop.virtual(Slot, "getSlotStackLimit", slot, .{}) -% stack.stack_size) {
                                n = oop.virtual(Slot, "getSlotStackLimit", slot, .{}) -% stack.stack_size;
                            }

                            if (n > held.getMaxStackSize() -% stack.stack_size) {
                                n = held.getMaxStackSize() -% stack.stack_size;
                            }

                            _ = held.splitStack(n);
                            if (held.stack_size == 0) {
                                inventory.setItemStack(null);
                            }

                            stack.stack_size +%= n;
                        }
                    } else if (stack.item_id == held.item_id and held.getMaxStackSize() > 1 and (!stack.getHasSubtypes() or stack.getItemDamage() == held.getItemDamage())) {
                        const n = stack.stack_size;
                        if (n > 0 and n +% held.stack_size <= held.getMaxStackSize()) {
                            held.stack_size +%= n;
                            _ = stack.splitStack(n);
                            if (stack.stack_size == 0) {
                                slot.putStack(null);
                            }

                            oop.virtual(Slot, "onPickupFromSlot", slot, .{inventory.getItemStack().?});
                        }
                    }
                } else {
                    const n: i32 = if (button == 0) stack.stack_size else java.int.idiv(stack.stack_size +% 1, 2);
                    const taken = slot.decrStackSize(n);
                    inventory.setItemStack(taken);
                    if (stack.stack_size == 0) {
                        slot.putStack(null);
                    }

                    oop.virtual(Slot, "onPickupFromSlot", slot, .{inventory.getItemStack().?});
                }
            } else if (cursor) |held| {
                if (oop.virtual(Slot, "isItemValid", slot, .{held})) {
                    var n: i32 = if (button == 0) held.stack_size else 1;
                    if (n > oop.virtual(Slot, "getSlotStackLimit", slot, .{})) {
                        n = oop.virtual(Slot, "getSlotStackLimit", slot, .{});
                    }

                    slot.putStack(self.newStack(held.splitStack(n)));
                    if (held.stack_size == 0) {
                        inventory.setItemStack(null);
                    }
                }
            }
        }
    }

    return result;
}

/// java: Container.onCraftGuiClosed(LEntityPlayer;)V
pub fn onCraftGuiClosed(_: *Container, player: *EntityPlayer) void {
    const inventory: *InventoryPlayer = &player.inventory;
    if (inventory.getItemStack()) |held| {
        player.dropPlayerItem(held);
        inventory.setItemStack(null);
    }
}

/// java: Container.onCraftMatrixChanged(LIInventory;)V
pub fn onCraftMatrixChanged(self: *Container, inventory: IInventory) void {
    if (self.matrix_changed_hook) |hook| return hook(self, inventory);
    oop.virtual(Container, "updateCraftingResults", self, .{});
}

/// java: Container.putStackInSlot(ILItemStack;)V
pub fn putStackInSlot(self: *Container, index: i32, stack: ?*ItemStack) void {
    self.getSlot(index).putStack(stack);
}

/// java: Container.putStacksInSlots([LItemStack;)V
pub fn putStacksInSlots(self: *Container, stacks: []const ?*ItemStack) void {
    for (stacks, 0..) |stack, i| {
        self.getSlot(@intCast(i)).putStack(stack);
    }
}

/// java: Container.func_20112_a(II)V
pub fn func_20112_a(_: *Container, _: i32, _: i32) void {}

/// java: Container.func_20111_a(LInventoryPlayer;)S
pub fn func_20111_a(self: *Container, _: *InventoryPlayer) i16 {
    self.field_20917_a +%= 1;
    return self.field_20917_a;
}

/// java: Container.func_20113_a(S)V
pub fn func_20113_a(_: *Container, _: i16) void {}

/// java: Container.func_20110_b(S)V
pub fn func_20110_b(_: *Container, _: i16) void {}

/// java: Container.isUsableByPlayer(LEntityPlayer;)Z
pub fn isUsableByPlayer(_: *Container, _: *EntityPlayer) bool {
    unreachable; // abstract
}

/// java: Container.func_28125_a(LItemStack;IIZ)V
pub fn func_28125_a(self: *Container, stack: *ItemStack, start: i32, end: i32, reverse: bool) void {
    var i = start;
    if (reverse) {
        i = end -% 1;
    }

    if (stack.isStackable()) {
        while (stack.stack_size > 0 and (!reverse and i < end or reverse and i >= start)) {
            const slot = self.slots.items[@intCast(i)];
            if (slot.getStack()) |there| {
                if (there.item_id == stack.item_id and (!stack.getHasSubtypes() or stack.getItemDamage() == there.getItemDamage())) {
                    const sum = there.stack_size +% stack.stack_size;
                    if (sum <= stack.getMaxStackSize()) {
                        stack.stack_size = 0;
                        there.stack_size = sum;
                        slot.onSlotChanged();
                    } else if (there.stack_size < stack.getMaxStackSize()) {
                        stack.stack_size -%= stack.getMaxStackSize() -% there.stack_size;
                        there.stack_size = stack.getMaxStackSize();
                        slot.onSlotChanged();
                    }
                }
            }

            if (reverse) {
                i -%= 1;
            } else {
                i +%= 1;
            }
        }
    }

    if (stack.stack_size > 0) {
        if (reverse) {
            i = end -% 1;
        } else {
            i = start;
        }

        while (!reverse and i < end or reverse and i >= start) {
            const slot = self.slots.items[@intCast(i)];
            if (slot.getStack() == null) {
                slot.putStack(self.newStack(stack.copy()));
                slot.onSlotChanged();
                stack.stack_size = 0;
                break;
            }

            if (reverse) {
                i -%= 1;
            } else {
                i +%= 1;
            }
        }
    }
}

/// java: Container.getCanCraft(LEntityPlayer;)Z (server only)
pub fn getCanCraft(self: *Container, player: *EntityPlayer) bool {
    return self.indexOfCraftBan(player) == null;
}

/// java: Container.setCanCraft(LEntityPlayer;Z)V (server only)
pub fn setCanCraft(self: *Container, player: *EntityPlayer, can: bool) void {
    if (can) {
        if (self.indexOfCraftBan(player)) |i| _ = self.field_20918_b.swapRemove(i);
    } else if (self.indexOfCraftBan(player) == null) {
        self.field_20918_b.append(self.gpa, player) catch @panic("OOM");
    }
}

// Entity.equals compares the entity ids.
fn indexOfCraftBan(self: *Container, player: *EntityPlayer) ?usize {
    const id = oop.cast(Entity, player).entity_id;
    for (self.field_20918_b.items, 0..) |other, i| {
        if (oop.cast(Entity, other).entity_id == id) return i;
    }
    return null;
}
