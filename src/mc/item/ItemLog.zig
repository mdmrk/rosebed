const oop = @import("java").oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const ItemBlock = @import("ItemBlock.zig");

const ItemLog = @This();

pub const Base = ItemBlock;

base: ItemBlock,

/// java: ItemLog.<init>(I)V
pub fn init(self: *ItemLog, id: i32) void {
    self.base.init(id);
    self.base.base.kind = .log;
    _ = self.base.base.setMaxDamage(0);
    _ = self.base.base.setHasSubtypes(true);
}

/// java: ItemLog.getIconFromDamage(I)I (client only)
pub fn getIconFromDamage(_: *ItemLog, damage: i32) i32 {
    return oop.virtual(Block, "getBlockTextureFromSideAndMetadata", Block.blocksList[@intCast(Blocks.id.wood)].?, .{ 2, damage });
}

/// java: ItemLog.getPlacedBlockMetadata(I)I
pub fn getPlacedBlockMetadata(_: *ItemLog, damage: i32) i32 {
    return damage;
}
