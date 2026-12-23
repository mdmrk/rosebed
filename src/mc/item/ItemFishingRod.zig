const oop = @import("java").oop;

const EntityFish = @import("../entity/EntityFish.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemFishingRod = @This();

pub const Base = Item;

base: Item,

/// java: ItemFishingRod.<init>(I)V
pub fn init(self: *ItemFishingRod, id: i32) void {
    self.base.init(.fishing_rod, id);
    _ = self.base.setMaxDamage(64);
    _ = self.base.setMaxStackSize(1);
}

/// java: ItemFishingRod.isFull3D()Z
pub fn isFull3D(_: *ItemFishingRod) bool {
    return true;
}

/// java: ItemFishingRod.shouldRotateAroundWhenRendering()Z
pub fn shouldRotateAroundWhenRendering(_: *ItemFishingRod) bool {
    return true;
}

/// java: ItemFishingRod.onItemRightClick(LItemStack;LWorld;LEntityPlayer;)LItemStack;
pub fn onItemRightClick(_: *ItemFishingRod, stack: *ItemStack, world: *World, player: *EntityPlayer) *ItemStack {
    if (player.fish_entity) |fish| {
        const damage = fish.catchFish();
        stack.damageItem(damage, &player.base.base);
        oop.virtual(EntityPlayer, "swingItem", player, .{});
    } else {
        world.playSoundAtEntity(&player.base.base, "random.bow", 0.5, @as(f32, 0.4) / (Item.itemRand.nextFloat() * 0.4 + 0.8));
        if (!world.isMultiplayerWorld()) {
            _ = world.entityJoinedWorld(&EntityFish.init(world, player).base);
        }

        oop.virtual(EntityPlayer, "swingItem", player, .{});
    }

    return stack;
}
