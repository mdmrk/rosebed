const std = @import("std");

const oop = @import("java").oop;

const Block = @import("../block/Block.zig");
const BlockCloth = @import("../block/BlockCloth.zig");
const Blocks = @import("../block/Blocks.zig");
const Item = @import("Item.zig");
const ItemBlock = @import("ItemBlock.zig");
const ItemDye = @import("ItemDye.zig");
const ItemStack = @import("ItemStack.zig");

const ItemCloth = @This();

pub const Base = ItemBlock;

base: ItemBlock,
// getItemNameIS builds its string here instead of allocating one.
name_buf: [Item.name_buf_len]u8 = undefined,

/// java: ItemCloth.<init>(I)V
pub fn init(self: *ItemCloth, id: i32) void {
    self.base.init(id);
    self.base.base.kind = .cloth;
    _ = self.base.base.setMaxDamage(0);
    _ = self.base.base.setHasSubtypes(true);
}

/// java: ItemCloth.getIconFromDamage(I)I (client only)
pub fn getIconFromDamage(_: *ItemCloth, damage: i32) i32 {
    return oop.virtual(Block, "getBlockTextureFromSideAndMetadata", Block.blocksList[@intCast(Blocks.id.cloth)].?, .{ 2, BlockCloth.func_21034_c(damage) });
}

/// java: ItemCloth.getPlacedBlockMetadata(I)I
pub fn getPlacedBlockMetadata(_: *ItemCloth, damage: i32) i32 {
    return damage;
}

/// java: ItemCloth.getItemNameIS(LItemStack;)Ljava/lang/String; (client only)
pub fn getItemNameIS(self: *ItemCloth, stack: *ItemStack) ?[]const u8 {
    const name = oop.super(ItemCloth, "getItemName", self, .{}) orelse "null";
    return std.fmt.bufPrint(&self.name_buf, "{s}.{s}", .{ name, ItemDye.dyeColors[@intCast(BlockCloth.func_21034_c(stack.getItemDamage()))] }) catch unreachable;
}
