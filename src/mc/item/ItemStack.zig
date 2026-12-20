const ItemStack = @This();

// TODO(port: ItemStack): only what DataWatcher needs so far.
stack_size: i32 = 0,
item_id: i32,
item_damage: i32,

pub fn init(item_id: i32, stack_size: i32, item_damage: i32) ItemStack {
    return .{ .item_id = item_id, .stack_size = stack_size, .item_damage = item_damage };
}

pub fn getItemDamage(self: ItemStack) i32 {
    return self.item_damage;
}
