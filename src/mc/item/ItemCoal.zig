const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemCoal = @This();

pub const Base = Item;

base: Item,

/// java: ItemCoal.<init>(I)V
pub fn init(self: *ItemCoal, id: i32) void {
    self.base.init(.coal, id);
    _ = self.base.setHasSubtypes(true);
    _ = self.base.setMaxDamage(0);
}

/// java: ItemCoal.getItemNameIS(LItemStack;)Ljava/lang/String; (client only)
pub fn getItemNameIS(_: *ItemCoal, stack: *ItemStack) ?[]const u8 {
    return if (stack.getItemDamage() == 1) "item.charcoal" else "item.coal";
}
