const java = @import("java");
const oop = java.oop;

const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const MovingObjectPosition = @import("../util/MovingObjectPosition.zig");
const Vec3D = @import("../util/Vec3D.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockTorch = @This();

pub const Base = Block;

base: Block,

/// java: BlockTorch.<init>(II)V
pub fn init(self: *BlockTorch, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.circuits);
    _ = self.base.setTickOnLoad(true);
}

/// java: BlockTorch.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockTorch, _: *World, _: i32, _: i32, _: i32) ?*AxisAlignedBB {
    return null;
}

/// java: BlockTorch.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockTorch) bool {
    return false;
}

// Server name: isACube.
/// java: BlockTorch.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockTorch) bool {
    return false;
}

/// java: BlockTorch.getRenderType()I
pub fn getRenderType(_: *BlockTorch) i32 {
    return 2;
}

/// java: BlockTorch.func_31032_h(LWorld;III)Z
fn canStandOn(_: *BlockTorch, world: *World, x: i32, y: i32, z: i32) bool {
    return world.isBlockNormalCube(x, y, z) or world.getBlockId(x, y, z) == Blocks.id.fence;
}

/// java: BlockTorch.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(self: *BlockTorch, world: *World, x: i32, y: i32, z: i32) bool {
    return if (world.isBlockNormalCube(x -% 1, y, z)) true else if (world.isBlockNormalCube(x +% 1, y, z)) true else if (world.isBlockNormalCube(x, y, z -% 1)) true else if (world.isBlockNormalCube(x, y, z +% 1)) true else self.canStandOn(world, x, y -% 1, z);
}

/// java: BlockTorch.onBlockPlaced(LWorld;IIII)V
pub fn onBlockPlaced(self: *BlockTorch, world: *World, x: i32, y: i32, z: i32, face: i32) void {
    var meta = world.getBlockMetadata(x, y, z);
    if (face == 1 and self.canStandOn(world, x, y -% 1, z)) {
        meta = 5;
    }

    if (face == 2 and world.isBlockNormalCube(x, y, z +% 1)) {
        meta = 4;
    }

    if (face == 3 and world.isBlockNormalCube(x, y, z -% 1)) {
        meta = 3;
    }

    if (face == 4 and world.isBlockNormalCube(x +% 1, y, z)) {
        meta = 2;
    }

    if (face == 5 and world.isBlockNormalCube(x -% 1, y, z)) {
        meta = 1;
    }

    world.setBlockMetadataWithNotify(x, y, z, meta);
}

/// java: BlockTorch.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockTorch, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    oop.super(BlockTorch, "updateTick", self, .{ world, x, y, z, rand });
    if (world.getBlockMetadata(x, y, z) == 0) {
        oop.virtual(Block, "onBlockAdded", &self.base, .{ world, x, y, z });
    }
}

/// java: BlockTorch.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockTorch, world: *World, x: i32, y: i32, z: i32) void {
    if (world.isBlockNormalCube(x -% 1, y, z)) {
        world.setBlockMetadataWithNotify(x, y, z, 1);
    } else if (world.isBlockNormalCube(x +% 1, y, z)) {
        world.setBlockMetadataWithNotify(x, y, z, 2);
    } else if (world.isBlockNormalCube(x, y, z -% 1)) {
        world.setBlockMetadataWithNotify(x, y, z, 3);
    } else if (world.isBlockNormalCube(x, y, z +% 1)) {
        world.setBlockMetadataWithNotify(x, y, z, 4);
    } else if (self.canStandOn(world, x, y -% 1, z)) {
        world.setBlockMetadataWithNotify(x, y, z, 5);
    }

    _ = self.dropTorchIfCantStay(world, x, y, z);
}

/// java: BlockTorch.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockTorch, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    if (self.dropTorchIfCantStay(world, x, y, z)) {
        const meta = world.getBlockMetadata(x, y, z);
        var drop = false;
        if (!world.isBlockNormalCube(x -% 1, y, z) and meta == 1) {
            drop = true;
        }

        if (!world.isBlockNormalCube(x +% 1, y, z) and meta == 2) {
            drop = true;
        }

        if (!world.isBlockNormalCube(x, y, z -% 1) and meta == 3) {
            drop = true;
        }

        if (!world.isBlockNormalCube(x, y, z +% 1) and meta == 4) {
            drop = true;
        }

        if (!self.canStandOn(world, x, y -% 1, z) and meta == 5) {
            drop = true;
        }

        if (drop) {
            self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
            _ = world.setBlockWithNotify(x, y, z, 0);
        }
    }
}

/// java: BlockTorch.dropTorchIfCantStay(LWorld;III)Z
fn dropTorchIfCantStay(self: *BlockTorch, world: *World, x: i32, y: i32, z: i32) bool {
    if (!oop.virtual(Block, "canPlaceBlockAt", &self.base, .{ world, x, y, z })) {
        self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
        _ = world.setBlockWithNotify(x, y, z, 0);
        return false;
    } else {
        return true;
    }
}

/// java: BlockTorch.collisionRayTrace(LWorld;IIILVec3D;LVec3D;)LMovingObjectPosition;
pub fn collisionRayTrace(self: *BlockTorch, world: *World, x: i32, y: i32, z: i32, from: Vec3D, to: Vec3D) ?MovingObjectPosition {
    const meta = world.getBlockMetadata(x, y, z) & 7;
    var half: f32 = 0.15;
    if (meta == 1) {
        self.base.setBlockBounds(0.0, 0.2, 0.5 - half, half * 2.0, 0.8, 0.5 + half);
    } else if (meta == 2) {
        self.base.setBlockBounds(1.0 - half * 2.0, 0.2, 0.5 - half, 1.0, 0.8, 0.5 + half);
    } else if (meta == 3) {
        self.base.setBlockBounds(0.5 - half, 0.2, 0.0, 0.5 + half, 0.8, half * 2.0);
    } else if (meta == 4) {
        self.base.setBlockBounds(0.5 - half, 0.2, 1.0 - half * 2.0, 0.5 + half, 0.8, 1.0);
    } else {
        half = 0.1;
        self.base.setBlockBounds(0.5 - half, 0.0, 0.5 - half, 0.5 + half, 0.6, 0.5 + half);
    }

    return oop.super(BlockTorch, "collisionRayTrace", self, .{ world, x, y, z, from, to });
}

/// java: BlockTorch.randomDisplayTick(LWorld;IIILjava/util/Random;)V
pub fn randomDisplayTick(_: *BlockTorch, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    const meta = world.getBlockMetadata(x, y, z);
    const px: f64 = @as(f32, @floatFromInt(x)) + 0.5;
    const py: f64 = @as(f32, @floatFromInt(y)) + 0.7;
    const pz: f64 = @as(f32, @floatFromInt(z)) + 0.5;
    const rise: f64 = @as(f32, 0.22);
    const lean: f64 = @as(f32, 0.27);
    if (meta == 1) {
        world.spawnParticle("smoke", px - lean, py + rise, pz, 0.0, 0.0, 0.0);
        world.spawnParticle("flame", px - lean, py + rise, pz, 0.0, 0.0, 0.0);
    } else if (meta == 2) {
        world.spawnParticle("smoke", px + lean, py + rise, pz, 0.0, 0.0, 0.0);
        world.spawnParticle("flame", px + lean, py + rise, pz, 0.0, 0.0, 0.0);
    } else if (meta == 3) {
        world.spawnParticle("smoke", px, py + rise, pz - lean, 0.0, 0.0, 0.0);
        world.spawnParticle("flame", px, py + rise, pz - lean, 0.0, 0.0, 0.0);
    } else if (meta == 4) {
        world.spawnParticle("smoke", px, py + rise, pz + lean, 0.0, 0.0, 0.0);
        world.spawnParticle("flame", px, py + rise, pz + lean, 0.0, 0.0, 0.0);
    } else {
        world.spawnParticle("smoke", px, py, pz, 0.0, 0.0, 0.0);
        world.spawnParticle("flame", px, py, pz, 0.0, 0.0, 0.0);
    }
}
