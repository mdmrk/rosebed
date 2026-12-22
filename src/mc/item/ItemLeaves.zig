const oop = @import("java").oop;

const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const ColorizerFoliage = @import("../world/ColorizerFoliage.zig");
const ItemBlock = @import("ItemBlock.zig");

const ItemLeaves = @This();

pub const Base = ItemBlock;

base: ItemBlock,

/// java: ItemLeaves.<init>(I)V
pub fn init(self: *ItemLeaves, id: i32) void {
    self.base.init(id);
    self.base.base.kind = .leaves;
    _ = self.base.base.setMaxDamage(0);
    _ = self.base.base.setHasSubtypes(true);
}

/// java: ItemLeaves.getPlacedBlockMetadata(I)I
pub fn getPlacedBlockMetadata(_: *ItemLeaves, damage: i32) i32 {
    return damage | 8;
}

/// java: ItemLeaves.getIconFromDamage(I)I (client only)
pub fn getIconFromDamage(_: *ItemLeaves, damage: i32) i32 {
    return oop.virtual(Block, "getBlockTextureFromSideAndMetadata", Block.blocksList[@intCast(Blocks.id.leaves)].?, .{ 0, damage });
}

/// java: ItemLeaves.getColorFromDamage(I)I (client only)
pub fn getColorFromDamage(_: *ItemLeaves, damage: i32) i32 {
    return if ((damage & 1) == 1) ColorizerFoliage.getFoliageColorPine() else if ((damage & 2) == 2) ColorizerFoliage.getFoliageColorBirch() else ColorizerFoliage.func_31073_c();
}
