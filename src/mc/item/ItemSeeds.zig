const Blocks = @import("../block/Blocks.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemSeeds = @This();

pub const Base = Item;

base: Item,
crop_id: i32, // java: field_318_a

/// java: ItemSeeds.<init>(II)V
pub fn init(self: *ItemSeeds, id: i32, crop_id: i32) void {
    self.base.init(.seeds, id);
    self.crop_id = crop_id;
}

/// java: ItemSeeds.onItemUse(LItemStack;LEntityPlayer;LWorld;IIII)Z
pub fn onItemUse(self: *ItemSeeds, stack: *ItemStack, _: *EntityPlayer, world: *World, x: i32, y: i32, z: i32, face: i32) bool {
    if (face != 1) {
        return false;
    } else {
        const block_id = world.getBlockId(x, y, z);
        if (block_id == Blocks.id.tilledField and world.isAirBlock(x, y +% 1, z)) {
            _ = world.setBlockWithNotify(x, y +% 1, z, self.crop_id);
            stack.stack_size -%= 1;
            return true;
        } else {
            return false;
        }
    }
}
