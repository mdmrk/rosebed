const java = @import("java");

const Items = @import("../item/Items.zig");
const Material = @import("Material.zig");
const Block = @import("Block.zig");

const BlockClay = @This();

pub const Base = Block;

base: Block,

/// java: BlockClay.<init>(II)V
pub fn init(self: *BlockClay, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.clay);
}

/// java: BlockClay.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockClay, _: i32, _: *java.Random) i32 {
    return Items.id.clay;
}

/// java: BlockClay.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockClay, _: *java.Random) i32 {
    return 4;
}
