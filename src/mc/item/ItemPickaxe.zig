const Block = @import("../block/Block.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const EnumToolMaterial = @import("../util/EnumToolMaterial.zig").EnumToolMaterial;
const ItemTool = @import("ItemTool.zig");

const ItemPickaxe = @This();

pub const Base = ItemTool;

base: ItemTool,

var blocks_effective_against: [17]*Block = undefined;

/// java: ItemPickaxe.<clinit>()V
pub fn clinit() void {
    for (&blocks_effective_against, [_]i32{
        Blocks.id.cobblestone,
        Blocks.id.stairDouble,
        Blocks.id.stairSingle,
        Blocks.id.stone,
        Blocks.id.sandStone,
        Blocks.id.cobblestoneMossy,
        Blocks.id.oreIron,
        Blocks.id.blockSteel,
        Blocks.id.oreCoal,
        Blocks.id.blockGold,
        Blocks.id.oreGold,
        Blocks.id.oreDiamond,
        Blocks.id.blockDiamond,
        Blocks.id.ice,
        Blocks.id.netherrack,
        Blocks.id.oreLapis,
        Blocks.id.blockLapis,
    }) |*block, id| {
        block.* = Block.blocksList[@intCast(id)].?;
    }
}

/// java: ItemPickaxe.<init>(ILEnumToolMaterial;)V
pub fn init(self: *ItemPickaxe, id: i32, material: EnumToolMaterial) void {
    // Java runs <clinit> on first use; the block instances never change after Block.<clinit>.
    clinit();
    self.base.init(.pickaxe, id, 2, material, &blocks_effective_against);
}

fn is(block: *Block, id: i32) bool {
    return block == Block.blocksList[@intCast(id)].?;
}

/// java: ItemPickaxe.canHarvestBlock(LBlock;)Z
pub fn canHarvestBlock(self: *ItemPickaxe, block: *Block) bool {
    const level = self.base.tool_material.getHarvestLevel();
    if (is(block, Blocks.id.obsidian)) return level == 3;
    if (is(block, Blocks.id.blockDiamond) or is(block, Blocks.id.oreDiamond)) return level >= 2;
    if (is(block, Blocks.id.blockGold) or is(block, Blocks.id.oreGold)) return level >= 2;
    if (is(block, Blocks.id.blockSteel) or is(block, Blocks.id.oreIron)) return level >= 1;
    if (is(block, Blocks.id.blockLapis) or is(block, Blocks.id.oreLapis)) return level >= 1;
    if (is(block, Blocks.id.oreRedstone) or is(block, Blocks.id.oreRedstoneGlowing)) return level >= 2;
    return if (block.block_material == Material.rock) true else block.block_material == Material.iron;
}
