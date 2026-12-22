const java = @import("java");
const oop = java.oop;

const IBlockAccess = @import("../world/IBlockAccess.zig");
const BlockFlower = @import("BlockFlower.zig");
const Block = @import("Block.zig");
const Items = @import("../item/Items.zig");

const BlockTallGrass = @This();

pub const Base = BlockFlower;

base: BlockFlower,

/// java: BlockTallGrass.<init>(II)V
pub fn init(self: *BlockTallGrass, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.init(kind, id, texture);
    const w: f32 = 0.4;
    self.base.base.setBlockBounds(0.5 - w, 0.0, 0.5 - w, 0.5 + w, 0.8, 0.5 + w);
}

/// java: BlockTallGrass.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockTallGrass, _: i32, meta: i32) i32 {
    if (meta == 1) return self.base.base.block_index_in_texture;
    if (meta == 2) return self.base.base.block_index_in_texture + 16 + 1;
    if (meta == 0) return self.base.base.block_index_in_texture + 16;
    return self.base.base.block_index_in_texture;
}

/// java: BlockTallGrass.colorMultiplier(LIBlockAccess;III)I
pub fn colorMultiplier(_: *BlockTallGrass, access: IBlockAccess, x: i32, y: i32, z: i32) i32 {
    const meta = access.getBlockMetadata(x, y, z);
    if (meta == 0) {
        return 16777215;
    } else {
        var hash: i64 = @as(i64, x *% 3129871 +% z *% 6129781 +% y);
        hash = hash *% hash *% 42317861 +% hash *% 11;
        const nx: i32 = @truncate(@as(i64, x) + (hash >> 14 & 31));
        const ny: i32 = @truncate(@as(i64, y) + (hash >> 19 & 31));
        const nz: i32 = @truncate(@as(i64, z) + (hash >> 24 & 31));
        _ = oop.virtual(IBlockAccess.WorldChunkManager, "getBiomes", access.getWorldChunkManager(), .{ nx, nz, 1, 1 });
        const temperature = access.getWorldChunkManager().temperature[0];
        const humidity = access.getWorldChunkManager().humidity[0];
        // TODO(port: render-1) return ColorizerGrass.getGrassColor(temperature, humidity)
        _ = temperature;
        _ = humidity;
        _ = ny;
        return 16777215;
    }
}

/// java: BlockTallGrass.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockTallGrass, meta: i32, rand: *java.Random) i32 {
    _ = meta;
    return if (rand.nextIntBound(8) == 0) Items.id.seeds else -1;
}
