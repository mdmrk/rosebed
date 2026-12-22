const ItemBlock = @import("ItemBlock.zig");

const ItemPiston = @This();

pub const Base = ItemBlock;

base: ItemBlock,

/// java: ItemPiston.<init>(I)V
pub fn init(self: *ItemPiston, id: i32) void {
    self.base.init(id);
    self.base.base.kind = .piston;
}

/// java: ItemPiston.getPlacedBlockMetadata(I)I
pub fn getPlacedBlockMetadata(_: *ItemPiston, _: i32) i32 {
    return 7;
}
