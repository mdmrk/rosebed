const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockSandStone = @This();

pub const Base = Block;

base: Block,

/// java: BlockSandStone.<init>(I)V
pub fn init(self: *BlockSandStone, kind: Block.Kind, id: i32) void {
    self.base.initWithTexture(kind, id, 192, Material.rock);
}

/// java: BlockSandStone.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockSandStone, face: i32) i32 {
    return if (face == 1) self.base.block_index_in_texture - 16 else if (face == 0) self.base.block_index_in_texture + 16 else self.base.block_index_in_texture;
}
