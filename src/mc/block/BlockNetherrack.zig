const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockNetherrack = @This();

pub const Base = Block;

base: Block,

/// java: BlockNetherrack.<init>(II)V
pub fn init(self: *BlockNetherrack, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.rock);
}
