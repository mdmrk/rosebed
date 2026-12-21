const java = @import("java");

const Blocks = @import("Blocks.zig");
const Items = @import("../item/Items.zig");
const Material = @import("Material.zig");
const Block = @import("Block.zig");

const BlockOre = @This();

pub const Base = Block;

base: Block,

/// java: BlockOre.<init>(II)V
pub fn init(self: *BlockOre, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.rock);
}

/// java: BlockOre.idDropped(ILjava/util/Random;)I
pub fn idDropped(self: *BlockOre, _: i32, _: *java.Random) i32 {
    if (self.base.block_id == Blocks.id.oreCoal) return Items.id.coal;
    if (self.base.block_id == Blocks.id.oreDiamond) return Items.id.diamond;
    if (self.base.block_id == Blocks.id.oreLapis) return Items.id.dyePowder;
    return self.base.block_id;
}

/// java: BlockOre.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(self: *BlockOre, rand: *java.Random) i32 {
    if (self.base.block_id == Blocks.id.oreLapis) return 4 + rand.nextIntBound(5);
    return 1;
}

/// java: BlockOre.damageDropped(I)I
pub fn damageDropped(self: *BlockOre, _: i32) i32 {
    if (self.base.block_id == Blocks.id.oreLapis) return 4;
    return 0;
}
