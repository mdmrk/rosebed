const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const EnumToolMaterial = @import("../util/EnumToolMaterial.zig").EnumToolMaterial;
const ItemTool = @import("ItemTool.zig");

const ItemAxe = @This();

pub const Base = ItemTool;

base: ItemTool,

var blocks_effective_against: [4]*Block = undefined;

/// java: ItemAxe.<clinit>()V
pub fn clinit() void {
    for (&blocks_effective_against, [_]i32{ Blocks.id.planks, Blocks.id.bookShelf, Blocks.id.wood, Blocks.id.chest }) |*block, id| {
        block.* = Block.blocksList[@intCast(id)].?;
    }
}

/// java: ItemAxe.<init>(ILEnumToolMaterial;)V
pub fn init(self: *ItemAxe, id: i32, material: EnumToolMaterial) void {
    // Java runs <clinit> on first use; the block instances never change after Block.<clinit>.
    clinit();
    self.base.init(.axe, id, 3, material, &blocks_effective_against);
}
