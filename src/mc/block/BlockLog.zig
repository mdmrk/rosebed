const java = @import("java");
const oop = java.oop;

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockLog = @This();

pub const Base = Block;

base: Block,

/// java: BlockLog.<init>(I)V
pub fn init(self: *BlockLog, kind: Block.Kind, id: i32) void {
    self.base.init(kind, id, Material.wood);
    self.base.block_index_in_texture = 20;
}

/// java: BlockLog.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockLog, _: *java.Random) i32 {
    return 1;
}

/// java: BlockLog.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockLog, _: i32, _: *java.Random) i32 {
    return Blocks.id.wood;
}

/// java: BlockLog.harvestBlock(LWorld;LEntityPlayer;IIII)V
pub fn harvestBlock(self: *BlockLog, world: *World, player: *EntityPlayer, x: i32, y: i32, z: i32, meta: i32) void {
    oop.super(BlockLog, "harvestBlock", self, .{ world, player, x, y, z, meta });
}

/// java: BlockLog.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(_: *BlockLog, world: *World, x: i32, y: i32, z: i32) void {
    const radius: i8 = 4;
    const range: i32 = @as(i32, radius) + 1;
    if (world.checkChunksExist(x - range, y - range, z - range, x + range, y + range, z + range)) {
        var dx: i32 = -@as(i32, radius);
        while (dx <= @as(i32, radius)) : (dx += 1) {
            var dy: i32 = -@as(i32, radius);
            while (dy <= @as(i32, radius)) : (dy += 1) {
                var dz: i32 = -@as(i32, radius);
                while (dz <= @as(i32, radius)) : (dz += 1) {
                    const bx = x + dx;
                    const by = y + dy;
                    const bz = z + dz;
                    const block_id = world.getBlockId(bx, by, bz);
                    if (block_id == Blocks.id.leaves) {
                        const meta = world.getBlockMetadata(bx, by, bz);
                        if ((meta & 8) == 0) {
                            _ = world.setBlockMetadata(bx, by, bz, meta | 8);
                        }
                    }
                }
            }
        }
    }
}

/// java: BlockLog.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(_: *BlockLog, face: i32, meta: i32) i32 {
    if (face == 1) return 21;
    if (face == 0) return 21;
    if (meta == 1) return 116;
    if (meta == 2) return 117;
    return 20;
}

/// java: BlockLog.damageDropped(I)I
pub fn damageDropped(_: *BlockLog, meta: i32) i32 {
    return meta;
}
