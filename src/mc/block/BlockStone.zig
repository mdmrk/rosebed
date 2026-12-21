const java = @import("java");

const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockStone = @This();

pub const Base = Block;

base: Block,

/// java: BlockStone.<init>(II)V
pub fn init(self: *BlockStone, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.rock);
}

/// java: BlockStone.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockStone, _: i32, _: *java.Random) i32 {
    return Blocks.id.cobblestone;
}
