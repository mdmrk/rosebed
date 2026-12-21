const java = @import("java");
const oop = java.oop;

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const EnumSkyBlock = @import("../util/EnumSkyBlock.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const Material = @import("Material.zig");
const Blocks = @import("Blocks.zig");
const Block = @import("Block.zig");
const BlockBreakable = @import("BlockBreakable.zig");
const World = @import("../world/World.zig");

const BlockIce = @This();

pub const Base = BlockBreakable;

base: BlockBreakable,

/// java: BlockIce.<init>(II)V
pub fn init(self: *BlockIce, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.init(kind, id, texture, Material.ice, false);
    self.base.base.slipperiness = 0.98;
    _ = self.base.base.setTickOnLoad(true);
}

/// java: BlockIce.getMobilityFlag()I
pub fn getMobilityFlag(_: *BlockIce) i32 {
    return 0;
}

/// java: BlockIce.getRenderBlockPass()I
pub fn getRenderBlockPass(_: *BlockIce) i32 {
    return 1;
}

/// java: BlockIce.harvestBlock(LWorld;LEntityPlayer;IIII)V
pub fn harvestBlock(self: *BlockIce, world: *World, player: *EntityPlayer, x: i32, y: i32, z: i32, meta: i32) void {
    self.base.base.harvestBlock(world, player, x, y, z, meta);
    const below = world.getBlockMaterial(x, y - 1, z);
    if (oop.virtual(Material, "getIsSolid", below, .{}) or oop.virtual(Material, "getIsLiquid", below, .{})) {
        _ = world.setBlockWithNotify(x, y, z, Blocks.id.waterMoving);
    }
}

/// java: BlockIce.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockIce, _: *java.Random) i32 {
    return 0;
}

/// java: BlockIce.shouldSideBeRendered(LIBlockAccess;IIII)Z
pub fn shouldSideBeRendered(self: *BlockIce, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) bool {
    return oop.super(BlockIce, "shouldSideBeRendered", self, .{ access, x, y, z, 1 - face });
}

/// java: BlockIce.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockIce, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    if (world.getSavedLightValue(EnumSkyBlock.EnumSkyBlock.block, x, y, z) > 11 - Block.lightOpacity[@intCast(self.base.base.block_id)]) {
        self.base.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
        _ = world.setBlockWithNotify(x, y, z, Blocks.id.waterStill);
    }
}
