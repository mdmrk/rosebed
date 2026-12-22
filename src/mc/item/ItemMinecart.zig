const BlockRail = @import("../block/BlockRail.zig");
const EntityMinecart = @import("../entity/EntityMinecart.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemMinecart = @This();

pub const Base = Item;

base: Item,
minecart_type: i32,

/// java: ItemMinecart.<init>(II)V
pub fn init(self: *ItemMinecart, id: i32, minecart_type: i32) void {
    self.base.init(.minecart, id);
    self.base.max_stack_size = 1;
    self.minecart_type = minecart_type;
}

/// java: ItemMinecart.onItemUse(LItemStack;LEntityPlayer;LWorld;IIII)Z
pub fn onItemUse(self: *ItemMinecart, stack: *ItemStack, _: *EntityPlayer, world: *World, x: i32, y: i32, z: i32, _: i32) bool {
    const block_id = world.getBlockId(x, y, z);
    if (BlockRail.isRailBlock(block_id)) {
        if (!world.isMultiplayerWorld()) {
            const cart = EntityMinecart.init(world, @as(f64, @as(f32, @floatFromInt(x)) + 0.5), @as(f64, @as(f32, @floatFromInt(y)) + 0.5), @as(f64, @as(f32, @floatFromInt(z)) + 0.5), self.minecart_type);
            _ = world.entityJoinedWorld(&cart.base);
        }

        stack.stack_size -%= 1;
        return true;
    } else {
        return false;
    }
}
