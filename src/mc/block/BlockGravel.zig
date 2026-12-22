const java = @import("java");

const Items = @import("../item/Items.zig");
const Block = @import("Block.zig");
const BlockSand = @import("BlockSand.zig");

const BlockGravel = @This();

pub const Base = BlockSand;

base: BlockSand,

/// java: BlockGravel.<init>(II)V
pub fn init(self: *BlockGravel, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.init(kind, id, texture);
}

/// java: BlockGravel.idDropped(ILjava/util/Random;)I
pub fn idDropped(self: *BlockGravel, _: i32, random: *java.Random) i32 {
    return if (random.nextIntBound(10) == 0) Items.id.flint else self.base.base.block_id;
}
