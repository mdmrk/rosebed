const java = @import("java");

const Items = @import("../item/Items.zig");
const Material = @import("Material.zig");
const Block = @import("Block.zig");

const BlockGlowStone = @This();

pub const Base = Block;

base: Block,

/// java: BlockGlowStone.<init>(IILMaterial;)V
pub fn init(self: *BlockGlowStone, kind: Block.Kind, id: i32, texture: i32, material: *Material) void {
    self.base.initWithTexture(kind, id, texture, material);
}

/// java: BlockGlowStone.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockGlowStone, rand: *java.Random) i32 {
    return 2 + rand.nextIntBound(3);
}

/// java: BlockGlowStone.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockGlowStone, _: i32, _: *java.Random) i32 {
    return Items.id.lightStoneDust;
}
