const java = @import("java");

const Block = @import("Block.zig");
const BlockBreakable = @import("BlockBreakable.zig");
const Material = @import("Material.zig");

const BlockGlass = @This();

pub const Base = BlockBreakable;

base: BlockBreakable,

/// java: BlockGlass.<init>(IILMaterial;Z)V
pub fn init(self: *BlockGlass, kind: Block.Kind, id: i32, texture: i32, material: *Material, local_flag: bool) void {
    self.base.init(kind, id, material, local_flag);
    // BlockBreakable has no texture constructor argument, the block index still comes from the Java ctor.
    self.base.base.block_index_in_texture = texture;
}

/// java: BlockGlass.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockGlass, _: *java.Random) i32 {
    return 0;
}

/// java: BlockGlass.getRenderBlockPass()I
pub fn getRenderBlockPass(_: *BlockGlass) i32 {
    return 0;
}
