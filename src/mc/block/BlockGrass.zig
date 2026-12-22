const java = @import("java");
const oop = java.oop;

const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockGrass = @This();

pub const Base = Block;

base: Block,

/// java: BlockGrass.<init>(I)V
pub fn init(self: *BlockGrass, kind: Block.Kind, id: i32) void {
    self.base.init(kind, id, Material.grassMaterial);
    self.base.block_index_in_texture = 3;
    _ = self.base.setTickOnLoad(true);
}

/// java: BlockGrass.colorMultiplier(LIBlockAccess;III)I
pub fn colorMultiplier(_: *BlockGrass, access: IBlockAccess, x: i32, _: i32, z: i32) i32 {
    _ = oop.virtual(IBlockAccess.WorldChunkManager, "getBiomes", access.getWorldChunkManager(), .{ x, z, 1, 1 });
    const temperature = access.getWorldChunkManager().temperature[0];
    const humidity = access.getWorldChunkManager().humidity[0];
    // TODO(port: render-1) return ColorizerGrass.getGrassColor(temperature, humidity)
    _ = temperature;
    _ = humidity;
    return 0;
}

/// java: BlockGrass.getBlockTexture(LIBlockAccess;IIII)I
pub fn getBlockTexture(_: *BlockGrass, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) i32 {
    if (face == 1) {
        return 0;
    } else if (face == 0) {
        return 2;
    } else {
        const mat = access.getBlockMaterial(x, y + 1, z);
        return if (mat != Material.snow and mat != Material.builtSnow) 3 else 68;
    }
}

/// java: BlockGrass.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockGrass, _: i32, rand: *java.Random) i32 {
    // TODO(port: block) Block.dirt.idDropped(0, rand) is not reachable yet; Block.dirt does not override idDropped, so the block id is what it returns
    _ = rand;
    return Blocks.id.dirt;
}

/// java: BlockGrass.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(_: *BlockGrass, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    if (!world.isMultiplayerWorld()) {
        if (world.getBlockLightValue(x, y + 1, z) < 4 and Block.lightOpacity[@intCast(world.getBlockId(x, y + 1, z))] > 2) {
            if (rand.nextIntBound(4) != 0) {
                return;
            }
            _ = world.setBlockWithNotify(x, y, z, Blocks.id.dirt);
        } else if (world.getBlockLightValue(x, y + 1, z) >= 9) {
            const nx = x + rand.nextIntBound(3) - 1;
            const ny = y + rand.nextIntBound(5) - 3;
            const nz = z + rand.nextIntBound(3) - 1;
            const above_id = world.getBlockId(nx, ny + 1, nz);
            if (world.getBlockId(nx, ny, nz) == Blocks.id.dirt and world.getBlockLightValue(nx, ny + 1, nz) >= 4 and Block.lightOpacity[@intCast(above_id)] <= 2) {
                _ = world.setBlockWithNotify(nx, ny, nz, Blocks.id.grass);
            }
        }
    }
}
