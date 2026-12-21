const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockCloth = @This();

pub const Base = Block;

base: Block,

/// java: BlockCloth.<init>()V
pub fn init(self: *BlockCloth, kind: Block.Kind) void {
    self.base.initWithTexture(kind, 35, 64, Material.cloth);
}

/// java: BlockCloth.damageDropped(I)I
pub fn damageDropped(_: *BlockCloth, meta: i32) i32 {
    return meta;
}

/// java: BlockCloth.func_21033_c(I)I (server)
pub fn func_21033_c(meta: i32) i32 {
    return (~meta) & 15;
}

/// java: BlockCloth.func_21034_c(I)I (client)
pub fn func_21034_c(meta: i32) i32 {
    return (~meta) & 15;
}

/// java: BlockCloth.func_21034_d(I)I (server)
pub fn func_21034_d(meta: i32) i32 {
    return (~meta) & 15;
}

/// java: BlockCloth.func_21035_d(I)I (client)
pub fn func_21035_d(meta: i32) i32 {
    return (~meta) & 15;
}

/// java: BlockCloth.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockCloth, _: i32, meta: i32) i32 {
    if (meta == 0) return self.base.block_index_in_texture;
    const inv = ~meta;
    return 113 + ((inv & 8) >> 3) + (inv & 7) * 16;
}
