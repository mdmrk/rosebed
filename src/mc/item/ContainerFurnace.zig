const std = @import("std");

const java = @import("java");

const TileEntityFurnace = @import("../block/TileEntityFurnace.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const InventoryPlayer = @import("../entity/InventoryPlayer.zig");
const Container = @import("Container.zig");
const ICrafting = @import("ICrafting.zig");
const IInventory = @import("IInventory.zig");
const ItemStack = @import("ItemStack.zig");
const Slot = @import("Slot.zig");
const SlotFurnace = @import("SlotFurnace.zig");

const oop = java.oop;

const ContainerFurnace = @This();

pub const Base = Container;

base: Container,
furnace: *TileEntityFurnace,
cook_time: i32 = 0,
burn_time: i32 = 0,
item_burn_time: i32 = 0,

/// java: ContainerFurnace.<init>(LInventoryPlayer;LTileEntityFurnace;)V
pub fn init(gpa: std.mem.Allocator, player_inventory: *InventoryPlayer, furnace: *TileEntityFurnace) std.mem.Allocator.Error!*ContainerFurnace {
    const self = try gpa.create(ContainerFurnace);
    self.* = .{ .base = .init(gpa), .furnace = furnace };
    self.base.kind = .furnace;
    const contents = IInventory.from(TileEntityFurnace, furnace);
    const inventory = IInventory.from(InventoryPlayer, player_inventory);
    self.base.addNewSlot(Slot.init(contents, 0, 56, 17));
    self.base.addNewSlot(Slot.init(contents, 1, 56, 53));
    self.base.addNewSlot(SlotFurnace.init(player_inventory.owner(), contents, 2, 116, 35));

    for (0..3) |row| {
        for (0..9) |col| {
            const r: i32 = @intCast(row);
            const c: i32 = @intCast(col);
            self.base.addNewSlot(Slot.init(inventory, c + r * 9 + 9, 8 + c * 18, 84 + r * 18));
        }
    }

    for (0..9) |col| {
        const c: i32 = @intCast(col);
        self.base.addNewSlot(Slot.init(inventory, c, 8 + c * 18, 142));
    }

    return self;
}

/// java: ContainerFurnace.onCraftGuiOpened(LICrafting;)V (server only)
pub fn onCraftGuiOpened(self: *ContainerFurnace, listener: ICrafting) error{ListenerAlreadyListening}!void {
    try oop.super(ContainerFurnace, "onCraftGuiOpened", self, .{listener});
    listener.updateCraftingInventoryInfo(&self.base, 0, self.furnace.furnace_cook_time);
    listener.updateCraftingInventoryInfo(&self.base, 1, self.furnace.furnace_burn_time);
    listener.updateCraftingInventoryInfo(&self.base, 2, self.furnace.current_item_burn_time);
}

/// java: ContainerFurnace.updateCraftingResults()V
pub fn updateCraftingResults(self: *ContainerFurnace) void {
    oop.super(ContainerFurnace, "updateCraftingResults", self, .{});

    var i: usize = 0;
    while (i < self.base.field_20121_g.items.len) : (i += 1) {
        const listener = self.base.field_20121_g.items[i];
        if (self.cook_time != self.furnace.furnace_cook_time) {
            listener.updateCraftingInventoryInfo(&self.base, 0, self.furnace.furnace_cook_time);
        }

        if (self.burn_time != self.furnace.furnace_burn_time) {
            listener.updateCraftingInventoryInfo(&self.base, 1, self.furnace.furnace_burn_time);
        }

        if (self.item_burn_time != self.furnace.current_item_burn_time) {
            listener.updateCraftingInventoryInfo(&self.base, 2, self.furnace.current_item_burn_time);
        }
    }

    self.cook_time = self.furnace.furnace_cook_time;
    self.burn_time = self.furnace.furnace_burn_time;
    self.item_burn_time = self.furnace.current_item_burn_time;
}

/// java: ContainerFurnace.func_20112_a(II)V
pub fn func_20112_a(self: *ContainerFurnace, id: i32, value: i32) void {
    if (id == 0) {
        self.furnace.furnace_cook_time = value;
    }

    if (id == 1) {
        self.furnace.furnace_burn_time = value;
    }

    if (id == 2) {
        self.furnace.current_item_burn_time = value;
    }
}

/// java: ContainerFurnace.isUsableByPlayer(LEntityPlayer;)Z
pub fn isUsableByPlayer(self: *ContainerFurnace, player: *EntityPlayer) bool {
    return self.furnace.canInteractWith(player);
}

/// java: ContainerFurnace.getStackInSlot(I)LItemStack;
pub fn getStackInSlot(self: *ContainerFurnace, index: i32) ?ItemStack {
    var result: ?ItemStack = null;
    const slot = self.base.slots.items[@intCast(index)];
    if (slot.getHasStack()) {
        const stack = slot.getStack().?;
        result = stack.copy();
        if (index == 2) {
            self.base.func_28125_a(stack, 3, 39, true);
        } else if (index >= 3 and index < 30) {
            self.base.func_28125_a(stack, 30, 39, false);
        } else if (index >= 30 and index < 39) {
            self.base.func_28125_a(stack, 3, 30, false);
        } else {
            self.base.func_28125_a(stack, 3, 39, false);
        }

        if (stack.stack_size == 0) {
            slot.putStack(null);
        } else {
            slot.onSlotChanged();
        }

        if (stack.stack_size == result.?.stack_size) {
            return null;
        }

        oop.virtual(Slot, "onPickupFromSlot", slot, .{stack});
    }

    return result;
}
