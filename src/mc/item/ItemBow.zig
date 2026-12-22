const EntityArrow = @import("../entity/EntityArrow.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const Items = @import("Items.zig");
const ItemStack = @import("ItemStack.zig");

const ItemBow = @This();

pub const Base = Item;

base: Item,

/// java: ItemBow.<init>(I)V
pub fn init(self: *ItemBow, id: i32) void {
    self.base.init(.bow, id);
    self.base.max_stack_size = 1;
}

/// java: ItemBow.onItemRightClick(LItemStack;LWorld;LEntityPlayer;)LItemStack;
pub fn onItemRightClick(_: *ItemBow, stack: *ItemStack, world: *World, player: *EntityPlayer) *ItemStack {
    if (player.inventory.consumeInventoryItem(Items.id.arrow)) {
        world.playSoundAtEntity(&player.base.base, "random.bow", 1.0, 1.0 / (Item.itemRand.nextFloat() * 0.4 + 0.8));
        if (!world.isMultiplayerWorld()) {
            const arrow = EntityArrow.init(world, &player.base);
            _ = world.entityJoinedWorld(&arrow.base);
        }
    }

    return stack;
}
