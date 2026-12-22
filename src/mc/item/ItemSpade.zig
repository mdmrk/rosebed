const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const EnumToolMaterial = @import("../util/EnumToolMaterial.zig").EnumToolMaterial;
const ItemTool = @import("ItemTool.zig");

const ItemSpade = @This();

pub const Base = ItemTool;

base: ItemTool,

var blocks_effective_against: [8]*Block = undefined;

/// java: ItemSpade.<clinit>()V
pub fn clinit() void {
    for (&blocks_effective_against, [_]i32{ Blocks.id.grass, Blocks.id.dirt, Blocks.id.sand, Blocks.id.gravel, Blocks.id.snow, Blocks.id.blockSnow, Blocks.id.blockClay, Blocks.id.tilledField }) |*block, id| {
        block.* = Block.blocksList[@intCast(id)].?;
    }
}

/// java: ItemSpade.<init>(ILEnumToolMaterial;)V
pub fn init(self: *ItemSpade, id: i32, material: EnumToolMaterial) void {
    // Java runs <clinit> on first use; the block instances never change after Block.<clinit>.
    clinit();
    self.base.init(.spade, id, 1, material, &blocks_effective_against);
}

/// java: ItemSpade.canHarvestBlock(LBlock;)Z
pub fn canHarvestBlock(_: *ItemSpade, block: *Block) bool {
    return if (block == Block.blocksList[@intCast(Blocks.id.snow)].?) true else block == Block.blocksList[@intCast(Blocks.id.blockSnow)].?;
}
