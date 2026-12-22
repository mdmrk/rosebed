const oop = @import("java").oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const ItemBlock = @import("ItemBlock.zig");

const ItemSapling = @This();

pub const Base = ItemBlock;

base: ItemBlock,

/// java: ItemSapling.<init>(I)V
pub fn init(self: *ItemSapling, id: i32) void {
    self.base.init(id);
    self.base.base.kind = .sapling;
    _ = self.base.base.setMaxDamage(0);
    _ = self.base.base.setHasSubtypes(true);
}

/// java: ItemSapling.getPlacedBlockMetadata(I)I
pub fn getPlacedBlockMetadata(_: *ItemSapling, damage: i32) i32 {
    return damage;
}

/// java: ItemSapling.getIconFromDamage(I)I (client only)
pub fn getIconFromDamage(_: *ItemSapling, damage: i32) i32 {
    return oop.virtual(Block, "getBlockTextureFromSideAndMetadata", Block.blocksList[@intCast(Blocks.id.sapling)].?, .{ 0, damage });
}
