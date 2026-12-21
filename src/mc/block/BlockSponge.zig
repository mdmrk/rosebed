const Block = @import("Block.zig");
const Material = @import("Material.zig");
const World = @import("../world/World.zig");

const BlockSponge = @This();

pub const Base = Block;

base: Block,

/// java: BlockSponge.<init>(I)V
pub fn init(self: *BlockSponge, kind: Block.Kind, id: i32) void {
    self.base.init(kind, id, Material.sponge);
    self.base.block_index_in_texture = 48;
}

/// java: BlockSponge.onBlockAdded(LWorld;III)V (body has no observable effect)
pub fn onBlockAdded(_: *BlockSponge, _: *World, _: i32, _: i32, _: i32) void {}

/// java: BlockSponge.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(_: *BlockSponge, world: *World, x: i32, y: i32, z: i32) void {
    const range: i8 = 2;
    var dx: i32 = -range;
    while (dx <= range) : (dx += 1) {
        var dy: i32 = -range;
        while (dy <= range) : (dy += 1) {
            var dz: i32 = -range;
            while (dz <= range) : (dz += 1) {
                world.notifyBlocksOfNeighborChange(x + dx, y + dy, z + dz, world.getBlockId(x + dx, y + dy, z + dz));
            }
        }
    }
}
