const java = @import("java");
const oop = java.oop;

const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemFood = @This();

pub const Base = Item;

base: Item,
heal_amount: i32,
is_wolfs_favorite_meat: bool,

/// java: ItemFood.<init>(IIZ)V
pub fn init(self: *ItemFood, id: i32, heal_amount: i32, is_wolfs_favorite_meat: bool) void {
    self.base.init(.food, id);
    self.heal_amount = heal_amount;
    self.is_wolfs_favorite_meat = is_wolfs_favorite_meat;
    self.base.max_stack_size = 1;
}

/// java: ItemFood.onItemRightClick(LItemStack;LWorld;LEntityPlayer;)LItemStack;
pub fn onItemRightClick(self: *ItemFood, stack: *ItemStack, _: *World, player: *EntityPlayer) *ItemStack {
    stack.stack_size -%= 1;
    oop.virtual(EntityLiving, "heal", oop.cast(EntityLiving, player), .{self.heal_amount});
    return stack;
}

/// java: ItemFood.getHealAmount()I
pub fn getHealAmount(self: *ItemFood) i32 {
    return self.heal_amount;
}

/// java: ItemFood.getIsWolfsFavoriteMeat()Z
pub fn getIsWolfsFavoriteMeat(self: *ItemFood) bool {
    return self.is_wolfs_favorite_meat;
}
