const oop = @import("java").oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemShears = @This();

pub const Base = Item;

base: Item,

/// java: ItemShears.<init>(I)V
pub fn init(self: *ItemShears, id: i32) void {
    self.base.init(.shears, id);
    _ = self.base.setMaxStackSize(1);
    _ = self.base.setMaxDamage(238);
}

/// java: ItemShears.onBlockDestroyed(LItemStack;IIIILEntityLiving;)Z
pub fn onBlockDestroyed(self: *ItemShears, stack: *ItemStack, id: i32, x: i32, y: i32, z: i32, entity: *EntityLiving) bool {
    if (id == Blocks.id.leaves or id == Blocks.id.web) {
        stack.damageItem(1, &entity.base);
    }

    return oop.super(ItemShears, "onBlockDestroyed", self, .{ stack, id, x, y, z, entity });
}

/// java: ItemShears.canHarvestBlock(LBlock;)Z
pub fn canHarvestBlock(_: *ItemShears, block: *Block) bool {
    return block.block_id == Blocks.id.web;
}

/// java: ItemShears.getStrVsBlock(LItemStack;LBlock;)F
pub fn getStrVsBlock(self: *ItemShears, stack: *ItemStack, block: *Block) f32 {
    return if (block.block_id != Blocks.id.web and block.block_id != Blocks.id.leaves) (if (block.block_id == Blocks.id.cloth) 5.0 else oop.super(ItemShears, "getStrVsBlock", self, .{ stack, block })) else 15.0;
}
