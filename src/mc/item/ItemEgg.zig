const EntityEgg = @import("../entity/EntityEgg.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemEgg = @This();

pub const Base = Item;

base: Item,

/// java: ItemEgg.<init>(I)V
pub fn init(self: *ItemEgg, id: i32) void {
    self.base.init(.egg, id);
    self.base.max_stack_size = 16;
}

/// java: ItemEgg.onItemRightClick(LItemStack;LWorld;LEntityPlayer;)LItemStack;
pub fn onItemRightClick(_: *ItemEgg, stack: *ItemStack, world: *World, player: *EntityPlayer) *ItemStack {
    stack.stack_size -%= 1;
    world.playSoundAtEntity(&player.base.base, "random.bow", 0.5, @as(f32, 0.4) / (Item.itemRand.nextFloat() * 0.4 + 0.8));
    if (!world.isMultiplayerWorld()) {
        _ = world.entityJoinedWorld(&EntityEgg.init(world, &player.base).base);
    }

    return stack;
}
