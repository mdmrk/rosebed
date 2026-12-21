const java = @import("java");

const Block = @import("Block.zig");
const BlockStone = @import("BlockStone.zig");
const Blocks = @import("Blocks.zig");

const BlockObsidian = @This();

pub const Base = BlockStone;

base: BlockStone,

/// java: BlockObsidian.<init>(II)V
pub fn init(self: *BlockObsidian, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.init(kind, id, texture);
}

/// java: BlockObsidian.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockObsidian, _: *java.Random) i32 {
    return 1;
}

/// java: BlockObsidian.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockObsidian, _: i32, _: *java.Random) i32 {
    return Blocks.id.obsidian;
}
