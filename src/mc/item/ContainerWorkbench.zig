const std = @import("std");

const java = @import("java");

const Blocks = @import("../block/Blocks.zig");
const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const InventoryPlayer = @import("../entity/InventoryPlayer.zig");
const World = @import("../world/World.zig");
const Container = @import("Container.zig");
const CraftingManager = @import("CraftingManager.zig");
const IInventory = @import("IInventory.zig");
const InventoryCrafting = @import("InventoryCrafting.zig");
const InventoryCraftResult = @import("InventoryCraftResult.zig");
const ItemStack = @import("ItemStack.zig");
const Slot = @import("Slot.zig");
const SlotCrafting = @import("SlotCrafting.zig");

const oop = java.oop;

const ContainerWorkbench = @This();

pub const Base = Container;

base: Container,
craft_matrix: *InventoryCrafting,
craft_result: InventoryCraftResult,
field_20133_c: *World,
field_20132_h: i32,
field_20131_i: i32,
field_20130_j: i32,

/// java: ContainerWorkbench.<init>(LInventoryPlayer;LWorld;III)V
pub fn init(gpa: std.mem.Allocator, player_inventory: *InventoryPlayer, world: *World, x: i32, y: i32, z: i32) std.mem.Allocator.Error!*ContainerWorkbench {
    const self = try gpa.create(ContainerWorkbench);
    self.* = .{ .base = .init(gpa), .craft_matrix = undefined, .craft_result = .init(), .field_20133_c = world, .field_20132_h = x, .field_20131_i = y, .field_20130_j = z };
    self.base.kind = .workbench;
    self.craft_matrix = try InventoryCrafting.init(gpa, &self.base, 3, 3);
    const matrix = IInventory.from(InventoryCrafting, self.craft_matrix);
    const inventory = IInventory.from(InventoryPlayer, player_inventory);
    self.base.addNewSlot(SlotCrafting.init(player_inventory.owner(), matrix, IInventory.from(InventoryCraftResult, &self.craft_result), 0, 124, 35));

    for (0..3) |row| {
        for (0..3) |col| {
            const r: i32 = @intCast(row);
            const c: i32 = @intCast(col);
            self.base.addNewSlot(Slot.init(matrix, c + r * 3, 30 + c * 18, 17 + r * 18));
        }
    }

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

    self.onCraftMatrixChanged(matrix);
    return self;
}

/// java: ContainerWorkbench.onCraftMatrixChanged(LIInventory;)V
pub fn onCraftMatrixChanged(self: *ContainerWorkbench, _: IInventory) void {
    const recipe = CraftingManager.getInstance().findMatchingRecipe(self.craft_matrix);
    self.craft_result.setInventorySlotContents(0, if (recipe) |stack| self.base.newStack(stack) else null);
}

/// java: ContainerWorkbench.onCraftGuiClosed(LEntityPlayer;)V
pub fn onCraftGuiClosed(self: *ContainerWorkbench, player: *EntityPlayer) void {
    oop.super(ContainerWorkbench, "onCraftGuiClosed", self, .{player});
    if (!self.field_20133_c.isMultiplayerWorld()) {
        var i: i32 = 0;
        while (i < 9) : (i += 1) {
            if (self.craft_matrix.getStackInSlot(i)) |stack| {
                player.dropPlayerItem(stack);
            }
        }
    }
}

/// java: ContainerWorkbench.isUsableByPlayer(LEntityPlayer;)Z
pub fn isUsableByPlayer(self: *ContainerWorkbench, player: *EntityPlayer) bool {
    if (self.field_20133_c.getBlockId(self.field_20132_h, self.field_20131_i, self.field_20130_j) != Blocks.id.workbench) return false;
    const x = @as(f64, @floatFromInt(self.field_20132_h)) + 0.5;
    const y = @as(f64, @floatFromInt(self.field_20131_i)) + 0.5;
    const z = @as(f64, @floatFromInt(self.field_20130_j)) + 0.5;
    return !(oop.cast(Entity, player).getDistanceSq(x, y, z) > 64.0);
}

/// java: ContainerWorkbench.getStackInSlot(I)LItemStack;
pub fn getStackInSlot(self: *ContainerWorkbench, index: i32) ?ItemStack {
    var result: ?ItemStack = null;
    const slot = self.base.slots.items[@intCast(index)];
    if (slot.getHasStack()) {
        const stack = slot.getStack().?;
        result = stack.copy();
        if (index == 0) {
            self.base.func_28125_a(stack, 10, 46, true);
        } else if (index >= 10 and index < 37) {
            self.base.func_28125_a(stack, 37, 46, false);
        } else if (index >= 37 and index < 46) {
            self.base.func_28125_a(stack, 10, 37, false);
        } else {
            self.base.func_28125_a(stack, 10, 46, false);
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
