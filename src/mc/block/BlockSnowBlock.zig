const java = @import("java");

const Items = @import("../item/Items.zig");
const EnumSkyBlock = @import("../util/EnumSkyBlock.zig");
const World = @import("../world/World.zig");
const Material = @import("Material.zig");
const Block = @import("Block.zig");

const BlockSnowBlock = @This();

pub const Base = Block;

base: Block,

/// java: BlockSnowBlock.<init>(II)V
pub fn init(self: *BlockSnowBlock, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.builtSnow);
    _ = self.base.setTickOnLoad(true);
}

/// java: BlockSnowBlock.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockSnowBlock, _: i32, _: *java.Random) i32 {
    return Items.id.snowball;
}

/// java: BlockSnowBlock.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockSnowBlock, _: *java.Random) i32 {
    return 4;
}

/// java: BlockSnowBlock.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockSnowBlock, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    if (world.getSavedLightValue(.block, x, y, z) > 11) {
        self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
        _ = world.setBlockWithNotify(x, y, z, 0);
    }
}
