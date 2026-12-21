const java = @import("java");

const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockBookshelf = @This();

pub const Base = Block;

base: Block,

/// java: BlockBookshelf.<init>(II)V
pub fn init(self: *BlockBookshelf, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.wood);
}

/// java: BlockBookshelf.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockBookshelf, face: i32) i32 {
    return if (face <= 1) 4 else self.base.block_index_in_texture;
}

/// java: BlockBookshelf.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockBookshelf, _: *java.Random) i32 {
    return 0;
}
