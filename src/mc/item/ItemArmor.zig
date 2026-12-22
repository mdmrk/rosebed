const java = @import("java");

const Item = @import("Item.zig");

const ItemArmor = @This();

pub const Base = Item;

base: Item,
armor_level: i32,
armor_type: i32,
damage_reduce_amount: i32,
render_index: i32,

/// java: ItemArmor.<clinit>()V
const damage_reduce_amount_array = [_]i32{ 3, 8, 6, 3 };
const max_damage_array = [_]i32{ 11, 16, 15, 13 };

/// java: ItemArmor.<init>(IIII)V
pub fn init(self: *ItemArmor, id: i32, armor_level: i32, render_index: i32, armor_type: i32) void {
    self.base.init(.armor, id);
    self.armor_level = armor_level;
    self.armor_type = armor_type;
    self.render_index = render_index;
    self.damage_reduce_amount = damage_reduce_amount_array[@intCast(armor_type)];
    _ = self.base.setMaxDamage(java.int.ishl(max_damage_array[@intCast(armor_type)] *% 3, armor_level));
    self.base.max_stack_size = 1;
}
