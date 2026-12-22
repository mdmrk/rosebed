const oop = @import("java").oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemRedstone = @This();

pub const Base = Item;

base: Item,

/// java: ItemRedstone.<init>(I)V
pub fn init(self: *ItemRedstone, id: i32) void {
    self.base.init(.redstone, id);
}

/// java: ItemRedstone.onItemUse(LItemStack;LEntityPlayer;LWorld;IIII)Z
pub fn onItemUse(_: *ItemRedstone, stack: *ItemStack, _: *EntityPlayer, world: *World, x_in: i32, y_in: i32, z_in: i32, face: i32) bool {
    var x = x_in;
    var y = y_in;
    var z = z_in;
    if (world.getBlockId(x, y, z) != Blocks.id.snow) {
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

        if (!world.isAirBlock(x, y, z)) {
            return false;
        }
    }

    const wire = Block.blocksList[@intCast(Blocks.id.redstoneWire)].?;
    if (oop.virtual(Block, "canPlaceBlockAt", wire, .{ world, x, y, z })) {
        stack.stack_size -%= 1;
        _ = world.setBlockWithNotify(x, y, z, wire.block_id);
    }

    return true;
}
