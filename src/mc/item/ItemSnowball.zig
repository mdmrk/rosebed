const EntityPlayer = @import("../entity/EntityPlayer.zig");
const EntitySnowball = @import("../entity/EntitySnowball.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemSnowball = @This();

pub const Base = Item;

base: Item,

/// java: ItemSnowball.<init>(I)V
pub fn init(self: *ItemSnowball, id: i32) void {
    self.base.init(.snowball, id);
    self.base.max_stack_size = 16;
}

/// java: ItemSnowball.onItemRightClick(LItemStack;LWorld;LEntityPlayer;)LItemStack;
pub fn onItemRightClick(_: *ItemSnowball, stack: *ItemStack, world: *World, player: *EntityPlayer) *ItemStack {
    stack.stack_size -%= 1;
    world.playSoundAtEntity(&player.base.base, "random.bow", 0.5, @as(f32, 0.4) / (Item.itemRand.nextFloat() * 0.4 + 0.8));
    if (!world.isMultiplayerWorld()) {
        _ = world.entityJoinedWorld(&EntitySnowball.init(world, &player.base).base);
    }

    return stack;
}
