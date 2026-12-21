const java = @import("java");
const oop = java.oop;

const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const BlockFlower = @import("BlockFlower.zig");

const BlockSapling = @This();

pub const Base = BlockFlower;

base: BlockFlower,

/// java: BlockSapling.<init>(II)V
pub fn init(self: *BlockSapling, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.init(kind, id, texture);
    const var3: f32 = 0.4;
    self.base.base.setBlockBounds(0.5 - var3, 0.0, 0.5 - var3, 0.5 + var3, var3 * 2.0, 0.5 + var3);
}

/// java: BlockSapling.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockSapling, world: *World, x: i32, y: i32, z: i32, random: *java.Random) void {
    if (!world.isMultiplayerWorld()) {
        _ = oop.super(BlockSapling, "updateTick", self, .{ world, x, y, z, random });
        if (world.getBlockLightValue(x, y + 1, z) >= 9 and random.nextIntBound(30) == 0) {
            const var6 = world.getBlockMetadata(x, y, z);
            if ((var6 & 8) == 0) {
                world.setBlockMetadataWithNotify(x, y, z, var6 | 8);
            } else {
                self.growTree(world, x, y, z, random);
            }
        }
    }
}

/// java: BlockSapling.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockSapling, side: i32, meta: i32) i32 {
    const var2 = meta & 3;
    return if (var2 == 1) 63 else if (var2 == 2) 79 else oop.super(BlockSapling, "getBlockTextureFromSideAndMetadata", self, .{ side, var2 });
}

/// java: BlockSapling.growTree(LWorld;IIILjava/util/Random;)V
pub fn growTree(self: *BlockSapling, world: *World, x: i32, y: i32, z: i32, random: *java.Random) void {
    const var6 = world.getBlockMetadata(x, y, z) & 3;
    _ = world.setBlock(x, y, z, 0);
    // TODO(port: WorldGenerator) - the generator selection below is a stub until the tree units are ported
    var generator: WorldGenerator = .{ .kind = if (var6 == 1) .taiga2 else if (var6 == 2) .forest else .trees };
    if (generator.kind == .trees and random.nextIntBound(10) == 0) {
        generator.kind = .big_tree;
    }

    if (!generator.generate(world, random, x, y, z)) {
        _ = world.setBlockAndMetadata(x, y, z, self.base.base.block_id, var6);
    }
}

/// java: BlockSapling.damageDropped(I)I
pub fn damageDropped(_: *BlockSapling, meta: i32) i32 {
    return meta & 3;
}

// TODO(port: WorldGenerator)
const WorldGenerator = struct {
    const Kind = enum { taiga2, forest, trees, big_tree };

    kind: Kind,

    fn generate(_: *WorldGenerator, _: *World, _: *java.Random, _: i32, _: i32, _: i32) bool {
        return false;
    }
};
