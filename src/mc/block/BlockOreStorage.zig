const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockOreStorage = @This();

pub const Base = Block;

base: Block,

/// java: BlockOreStorage.<init>(II)V
pub fn init(self: *BlockOreStorage, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.init(kind, id, Material.iron);
    self.base.block_index_in_texture = texture;
}

/// java: BlockOreStorage.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockOreStorage, _: i32) i32 {
    return self.base.block_index_in_texture;
}
