const EntityPainting = @import("../entity/EntityPainting.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemPainting = @This();

pub const Base = Item;

base: Item,

/// java: ItemPainting.<init>(I)V
pub fn init(self: *ItemPainting, id: i32) void {
    self.base.init(.painting, id);
}

/// java: ItemPainting.onItemUse(LItemStack;LEntityPlayer;LWorld;IIII)Z
pub fn onItemUse(_: *ItemPainting, stack: *ItemStack, _: *EntityPlayer, world: *World, x: i32, y: i32, z: i32, face: i32) bool {
    if (face == 0) {
        return false;
    } else if (face == 1) {
        return false;
    } else {
        var direction: i8 = 0;
        if (face == 4) {
            direction = 1;
        }

        if (face == 3) {
            direction = 2;
        }

        if (face == 5) {
            direction = 3;
        }

        const painting = EntityPainting.init(world, x, y, z, direction);
        var joined = false;
        // Java leaves a painting that never joins the world to the collector.
        defer if (!joined) painting.destroy();
        if (painting.func_410_i()) {
            if (!world.isMultiplayerWorld()) {
                joined = world.entityJoinedWorld(&painting.base);
            }

            stack.stack_size -%= 1;
        }

        return true;
    }
}
