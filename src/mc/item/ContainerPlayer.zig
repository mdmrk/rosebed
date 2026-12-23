const std = @import("std");

const java = @import("java");

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const InventoryPlayer = @import("../entity/InventoryPlayer.zig");
const Container = @import("Container.zig");
const CraftingManager = @import("CraftingManager.zig");
const IInventory = @import("IInventory.zig");
const InventoryCrafting = @import("InventoryCrafting.zig");
const InventoryCraftResult = @import("InventoryCraftResult.zig");
const ItemStack = @import("ItemStack.zig");
const Slot = @import("Slot.zig");
const SlotArmor = @import("SlotArmor.zig");
const SlotCrafting = @import("SlotCrafting.zig");

const oop = java.oop;

const ContainerPlayer = @This();

pub const Base = Container;

base: Container,
craft_matrix: *InventoryCrafting,
craft_result: InventoryCraftResult,
is_single_player: bool,

/// java: ContainerPlayer.<init>(LInventoryPlayer;)V
pub fn init(gpa: std.mem.Allocator, player_inventory: *InventoryPlayer) std.mem.Allocator.Error!*ContainerPlayer {
    return initSinglePlayer(gpa, player_inventory, true);
}

/// java: ContainerPlayer.<init>(LInventoryPlayer;Z)V
pub fn initSinglePlayer(gpa: std.mem.Allocator, player_inventory: *InventoryPlayer, single_player: bool) std.mem.Allocator.Error!*ContainerPlayer {
    const self = try gpa.create(ContainerPlayer);
    self.* = .{ .base = .init(gpa), .craft_matrix = undefined, .craft_result = .init(), .is_single_player = single_player };
    self.base.kind = .player;
    self.craft_matrix = try InventoryCrafting.init(gpa, &self.base, 2, 2);
    const matrix = IInventory.from(InventoryCrafting, self.craft_matrix);
    const inventory = IInventory.from(InventoryPlayer, player_inventory);
    self.base.addNewSlot(SlotCrafting.init(player_inventory.owner(), matrix, IInventory.from(InventoryCraftResult, &self.craft_result), 0, 144, 36));

    for (0..2) |row| {
        for (0..2) |col| {
            const r: i32 = @intCast(row);
            const c: i32 = @intCast(col);
            self.base.addNewSlot(Slot.init(matrix, c + r * 2, 88 + c * 18, 26 + r * 18));
        }
    }

    for (0..4) |i| {
        const armor: i32 = @intCast(i);
        self.base.addNewSlot(SlotArmor.init(self, inventory, player_inventory.getSizeInventory() - 1 - armor, 8, 8 + armor * 18, armor));
    }

    for (0..3) |row| {
        for (0..9) |col| {
            const r: i32 = @intCast(row);
            const c: i32 = @intCast(col);
            self.base.addNewSlot(Slot.init(inventory, c + (r + 1) * 9, 8 + c * 18, 84 + r * 18));
        }
    }

    for (0..9) |col| {
        const c: i32 = @intCast(col);
        self.base.addNewSlot(Slot.init(inventory, c, 8 + c * 18, 142));
    }

    self.onCraftMatrixChanged(matrix);
    return self;
}

/// java: ContainerPlayer.onCraftMatrixChanged(LIInventory;)V
pub fn onCraftMatrixChanged(self: *ContainerPlayer, _: IInventory) void {
    const recipe = CraftingManager.getInstance().findMatchingRecipe(self.craft_matrix);
    self.craft_result.setInventorySlotContents(0, if (recipe) |stack| self.base.newStack(stack) else null);
}

/// java: ContainerPlayer.onCraftGuiClosed(LEntityPlayer;)V
pub fn onCraftGuiClosed(self: *ContainerPlayer, player: *EntityPlayer) void {
    oop.super(ContainerPlayer, "onCraftGuiClosed", self, .{player});

    var i: i32 = 0;
    while (i < 4) : (i += 1) {
        if (self.craft_matrix.getStackInSlot(i)) |stack| {
            player.dropPlayerItem(stack);
            self.craft_matrix.setInventorySlotContents(i, null);
        }
    }
}

/// java: ContainerPlayer.isUsableByPlayer(LEntityPlayer;)Z
pub fn isUsableByPlayer(_: *ContainerPlayer, _: *EntityPlayer) bool {
    return true;
}

/// java: ContainerPlayer.getStackInSlot(I)LItemStack;
pub fn getStackInSlot(self: *ContainerPlayer, index: i32) ?ItemStack {
    var result: ?ItemStack = null;
    const slot = self.base.slots.items[@intCast(index)];
    if (slot.getHasStack()) {
        const stack = slot.getStack().?;
        result = stack.copy();
        if (index == 0) {
            self.base.func_28125_a(stack, 9, 45, true);
        } else if (index >= 9 and index < 36) {
            self.base.func_28125_a(stack, 36, 45, false);
        } else if (index >= 36 and index < 45) {
            self.base.func_28125_a(stack, 9, 36, false);
        } else {
            self.base.func_28125_a(stack, 9, 45, false);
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
