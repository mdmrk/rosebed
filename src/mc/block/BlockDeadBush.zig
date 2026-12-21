const java = @import("java");

const Block = @import("Block.zig");
const BlockFlower = @import("BlockFlower.zig");
const Blocks = @import("Blocks.zig");

const BlockDeadBush = @This();

pub const Base = BlockFlower;

base: BlockFlower,

/// java: BlockDeadBush.<init>(II)V
pub fn init(self: *BlockDeadBush, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.init(kind, id, texture);
    const inset: f32 = 0.4;
    self.base.base.setBlockBounds(0.5 - inset, 0.0, 0.5 - inset, 0.5 + inset, 0.8, 0.5 + inset);
}

/// java: BlockDeadBush.canThisPlantGrowOnThisBlockID(I)Z
pub fn canThisPlantGrowOnThisBlockID(_: *BlockDeadBush, id: i32) bool {
    return id == Blocks.id.sand;
}

/// java: BlockDeadBush.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockDeadBush, _: i32, _: i32) i32 {
    return self.base.base.block_index_in_texture;
}

/// java: BlockDeadBush.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockDeadBush, _: i32, _: *java.Random) i32 {
    return -1;
}
