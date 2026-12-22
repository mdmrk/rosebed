const std = @import("std");

const oop = @import("java").oop;

const Block = @import("../block/Block.zig");
const BlockStep = @import("../block/BlockStep.zig");
const Blocks = @import("../block/Blocks.zig");
const Item = @import("Item.zig");
const ItemBlock = @import("ItemBlock.zig");
const ItemStack = @import("ItemStack.zig");

const ItemSlab = @This();

pub const Base = ItemBlock;

base: ItemBlock,
// getItemNameIS builds its string here instead of allocating one.
name_buf: [Item.name_buf_len]u8 = undefined,

/// java: ItemSlab.<init>(I)V
pub fn init(self: *ItemSlab, id: i32) void {
    self.base.init(id);
    self.base.base.kind = .slab;
    _ = self.base.base.setMaxDamage(0);
    _ = self.base.base.setHasSubtypes(true);
}

/// java: ItemSlab.getIconFromDamage(I)I (client only)
pub fn getIconFromDamage(_: *ItemSlab, damage: i32) i32 {
    return oop.virtual(Block, "getBlockTextureFromSideAndMetadata", Block.blocksList[@intCast(Blocks.id.stairSingle)].?, .{ 2, damage });
}

/// java: ItemSlab.getPlacedBlockMetadata(I)I
pub fn getPlacedBlockMetadata(_: *ItemSlab, damage: i32) i32 {
    return damage;
}

/// java: ItemSlab.getItemNameIS(LItemStack;)Ljava/lang/String; (client only)
pub fn getItemNameIS(self: *ItemSlab, stack: *ItemStack) ?[]const u8 {
    const name = oop.super(ItemSlab, "getItemName", self, .{}) orelse "null";
    return std.fmt.bufPrint(&self.name_buf, "{s}.{s}", .{ name, BlockStep.step_types[@intCast(stack.getItemDamage())] }) catch unreachable;
}
