const Blocks = @import("../block/Blocks.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemFlintAndSteel = @This();

pub const Base = Item;

base: Item,

/// java: ItemFlintAndSteel.<init>(I)V
pub fn init(self: *ItemFlintAndSteel, id: i32) void {
    self.base.init(.flint_and_steel, id);
    self.base.max_stack_size = 1;
    _ = self.base.setMaxDamage(64);
}

/// java: ItemFlintAndSteel.onItemUse(LItemStack;LEntityPlayer;LWorld;IIII)Z
pub fn onItemUse(_: *ItemFlintAndSteel, stack: *ItemStack, player: *EntityPlayer, world: *World, x_in: i32, y_in: i32, z_in: i32, face: i32) bool {
    var x = x_in;
    var y = y_in;
    var z = z_in;
    if (face == 0) {
        y -%= 1;
    }

    if (face == 1) {
        y +%= 1;
    }

    if (face == 2) {
        z -%= 1;
    }

    if (face == 3) {
        z +%= 1;
    }

    if (face == 4) {
        x -%= 1;
    }

    if (face == 5) {
        x +%= 1;
    }

    const block_id = world.getBlockId(x, y, z);
    if (block_id == 0) {
        world.playSoundEffect(@as(f64, @floatFromInt(x)) + 0.5, @as(f64, @floatFromInt(y)) + 0.5, @as(f64, @floatFromInt(z)) + 0.5, "fire.ignite", 1.0, Item.itemRand.nextFloat() * 0.4 + 0.8);
        _ = world.setBlockWithNotify(x, y, z, Blocks.id.fire);
    }

    stack.damageItem(1, &player.base.base);
    return true;
}
