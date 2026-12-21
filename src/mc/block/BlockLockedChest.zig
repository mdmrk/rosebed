const java = @import("java");
const oop = java.oop;

const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockLockedChest = @This();

pub const Base = Block;

base: Block,

/// java: BlockLockedChest.<init>(I)V
pub fn init(self: *BlockLockedChest, kind: Block.Kind, id: i32) void {
    self.base.init(kind, id, Material.wood);
    self.base.block_index_in_texture = 26;
}

/// java: BlockLockedChest.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(_: *BlockLockedChest, _: *World, _: i32, _: i32, _: i32) bool {
    return true;
}

/// java: BlockLockedChest.getBlockTexture(LIBlockAccess;IIII)I
pub fn getBlockTexture(self: *BlockLockedChest, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) i32 {
    if (face == 1) {
        return self.base.block_index_in_texture - 1;
    } else if (face == 0) {
        return self.base.block_index_in_texture - 1;
    } else {
        const block_id_zm = access.getBlockId(x, y, z - 1);
        const block_id_zp = access.getBlockId(x, y, z + 1);
        const block_id_xm = access.getBlockId(x - 1, y, z);
        const block_id_xp = access.getBlockId(x + 1, y, z);
        var var10: i8 = 3;
        if (Block.opaqueCubeLookup[@intCast(block_id_zm)] and !Block.opaqueCubeLookup[@intCast(block_id_zp)]) {
            var10 = 3;
        }

        if (Block.opaqueCubeLookup[@intCast(block_id_zp)] and !Block.opaqueCubeLookup[@intCast(block_id_zm)]) {
            var10 = 2;
        }

        if (Block.opaqueCubeLookup[@intCast(block_id_xm)] and !Block.opaqueCubeLookup[@intCast(block_id_xp)]) {
            var10 = 5;
        }

        if (Block.opaqueCubeLookup[@intCast(block_id_xp)] and !Block.opaqueCubeLookup[@intCast(block_id_xm)]) {
            var10 = 4;
        }

        return if (face == var10) self.base.block_index_in_texture + 1 else self.base.block_index_in_texture;
    }
}

/// java: BlockLockedChest.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockLockedChest, face: i32) i32 {
    return if (face == 1) self.base.block_index_in_texture - 1 else if (face == 0) self.base.block_index_in_texture - 1 else if (face == 3) self.base.block_index_in_texture + 1 else self.base.block_index_in_texture;
}

/// java: BlockLockedChest.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(_: *BlockLockedChest, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    _ = world.setBlockWithNotify(x, y, z, 0);
}
