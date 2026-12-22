const std = @import("std");

const oop = @import("java").oop;

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const ItemFood = @import("ItemFood.zig");
const ItemStack = @import("ItemStack.zig");
const Items = @import("Items.zig");

const ItemSoup = @This();

pub const Base = ItemFood;

base: ItemFood,

/// java: ItemSoup.<init>(II)V
pub fn init(self: *ItemSoup, id: i32, heal_amount: i32) void {
    self.base.init(id, heal_amount, false);
    self.base.base.kind = .soup;
}

/// java: ItemSoup.onItemRightClick(LItemStack;LWorld;LEntityPlayer;)LItemStack;
pub fn onItemRightClick(self: *ItemSoup, stack: *ItemStack, world: *World, player: *EntityPlayer) *ItemStack {
    _ = oop.super(ItemSoup, "onItemRightClick", self, .{ stack, world, player });
    // Java's `new ItemStack(item)`: the caller tells it apart from the used stack by identity.
    const bowl = std.heap.smp_allocator.create(ItemStack) catch @panic("OOM");
    bowl.* = .init(Items.id.bowlEmpty, 1, 0);
    return bowl;
}
