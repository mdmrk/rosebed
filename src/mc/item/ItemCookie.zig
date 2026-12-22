const ItemFood = @import("ItemFood.zig");

const ItemCookie = @This();

pub const Base = ItemFood;

base: ItemFood,

/// java: ItemCookie.<init>(IIZI)V
pub fn init(self: *ItemCookie, id: i32, heal_amount: i32, is_wolfs_favorite_meat: bool, max_stack_size: i32) void {
    self.base.init(id, heal_amount, is_wolfs_favorite_meat);
    self.base.base.kind = .cookie;
    self.base.base.max_stack_size = max_stack_size;
}
