const std = @import("std");

const java = @import("java");
const oop = java.oop;

const RedstoneUpdateInfo = @import("../util/RedstoneUpdateInfo.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const BlockTorch = @import("BlockTorch.zig");

const BlockRedstoneTorch = @This();

pub const Base = BlockTorch;

base: BlockTorch,
torch_active: bool,

/// java: BlockRedstoneTorch.<clinit>()V
pub var torch_updates: std.ArrayList(RedstoneUpdateInfo) = .empty;

/// java: BlockRedstoneTorch.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockRedstoneTorch, face: i32, meta: i32) i32 {
    if (face == 1) {
        // TODO(port: BlockRedstoneTorch): redstoneWire is not ported; 164 is the texture index it is built with.
        const wire = Block.blocksList[Blocks.id.redstoneWire] orelse return 164;
        return oop.virtual(Block, "getBlockTextureFromSideAndMetadata", wire, .{ face, meta });
    }

    return oop.super(BlockRedstoneTorch, "getBlockTextureFromSideAndMetadata", self, .{ face, meta });
}

/// java: BlockRedstoneTorch.checkForBurnout(LWorld;IIIZ)Z
fn checkForBurnout(_: *BlockRedstoneTorch, world: *World, x: i32, y: i32, z: i32, add: bool) bool {
    if (add) {
        torch_updates.append(std.heap.smp_allocator, RedstoneUpdateInfo.init(x, y, z, world.getWorldTime())) catch @panic("OOM");
    }

    var count: i32 = 0;

    for (torch_updates.items) |update| {
        if (update.x == x and update.y == y and update.z == z) {
            count +%= 1;
            if (count >= 8) {
                return true;
            }
        }
    }

    return false;
}

/// java: BlockRedstoneTorch.<init>(IIZ)V
pub fn init(self: *BlockRedstoneTorch, kind: Block.Kind, id: i32, texture: i32, active: bool) void {
    self.base.init(kind, id, texture);
    self.torch_active = active;
    _ = self.base.base.setTickOnLoad(true);
}

/// java: BlockRedstoneTorch.tickRate()I
pub fn tickRate(_: *BlockRedstoneTorch) i32 {
    return 2;
}

/// java: BlockRedstoneTorch.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockRedstoneTorch, world: *World, x: i32, y: i32, z: i32) void {
    if (world.getBlockMetadata(x, y, z) == 0) {
        oop.super(BlockRedstoneTorch, "onBlockAdded", self, .{ world, x, y, z });
    }

    if (self.torch_active) {
        const id = self.base.base.block_id;
        world.notifyBlocksOfNeighborChange(x, y -% 1, z, id);
        world.notifyBlocksOfNeighborChange(x, y +% 1, z, id);
        world.notifyBlocksOfNeighborChange(x -% 1, y, z, id);
        world.notifyBlocksOfNeighborChange(x +% 1, y, z, id);
        world.notifyBlocksOfNeighborChange(x, y, z -% 1, id);
        world.notifyBlocksOfNeighborChange(x, y, z +% 1, id);
    }
}

/// java: BlockRedstoneTorch.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(self: *BlockRedstoneTorch, world: *World, x: i32, y: i32, z: i32) void {
    if (self.torch_active) {
        const id = self.base.base.block_id;
        world.notifyBlocksOfNeighborChange(x, y -% 1, z, id);
        world.notifyBlocksOfNeighborChange(x, y +% 1, z, id);
        world.notifyBlocksOfNeighborChange(x -% 1, y, z, id);
        world.notifyBlocksOfNeighborChange(x +% 1, y, z, id);
        world.notifyBlocksOfNeighborChange(x, y, z -% 1, id);
        world.notifyBlocksOfNeighborChange(x, y, z +% 1, id);
    }
}

/// java: BlockRedstoneTorch.isPoweringTo(LIBlockAccess;IIII)Z
pub fn isPoweringTo(self: *BlockRedstoneTorch, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) bool {
    if (!self.torch_active) {
        return false;
    } else {
        const meta = access.getBlockMetadata(x, y, z);
        return if (meta == 5 and face == 1) false else if (meta == 3 and face == 3) false else if (meta == 4 and face == 2) false else if (meta == 1 and face == 5) false else meta != 2 or face != 4;
    }
}

// Server name: func_30003_g.
/// java: BlockRedstoneTorch.func_30002_h(LWorld;III)Z
fn isAttachedBlockPowered(_: *BlockRedstoneTorch, world: *World, x: i32, y: i32, z: i32) bool {
    const meta = world.getBlockMetadata(x, y, z);
    return if (meta == 5 and world.isBlockIndirectlyProvidingPowerTo(x, y -% 1, z, 0)) true else if (meta == 3 and world.isBlockIndirectlyProvidingPowerTo(x, y, z -% 1, 2)) true else if (meta == 4 and world.isBlockIndirectlyProvidingPowerTo(x, y, z +% 1, 3)) true else if (meta == 1 and world.isBlockIndirectlyProvidingPowerTo(x -% 1, y, z, 4)) true else meta == 2 and world.isBlockIndirectlyProvidingPowerTo(x +% 1, y, z, 5);
}

/// java: BlockRedstoneTorch.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockRedstoneTorch, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    const powered = self.isAttachedBlockPowered(world, x, y, z);

    while (torch_updates.items.len > 0 and world.getWorldTime() -% torch_updates.items[0].update_time > 100) {
        _ = torch_updates.orderedRemove(0);
    }

    if (self.torch_active) {
        if (powered) {
            _ = world.setBlockAndMetadataWithNotify(x, y, z, Blocks.id.torchRedstoneIdle, world.getBlockMetadata(x, y, z));
            if (self.checkForBurnout(world, x, y, z, true)) {
                const sound_x: f32 = @as(f32, @floatFromInt(x)) + 0.5;
                const sound_y: f32 = @as(f32, @floatFromInt(y)) + 0.5;
                const sound_z: f32 = @as(f32, @floatFromInt(z)) + 0.5;
                const first = world.rand.nextFloat();
                const second = world.rand.nextFloat();
                world.playSoundEffect(sound_x, sound_y, sound_z, "random.fizz", 0.5, 2.6 + (first - second) * 0.8);

                var i: i32 = 0;
                while (i < 5) : (i +%= 1) {
                    const px = @as(f64, @floatFromInt(x)) + rand.nextDouble() * 0.6 + 0.2;
                    const py = @as(f64, @floatFromInt(y)) + rand.nextDouble() * 0.6 + 0.2;
                    const pz = @as(f64, @floatFromInt(z)) + rand.nextDouble() * 0.6 + 0.2;
                    world.spawnParticle("smoke", px, py, pz, 0.0, 0.0, 0.0);
                }
            }
        }
    } else if (!powered and !self.checkForBurnout(world, x, y, z, false)) {
        _ = world.setBlockAndMetadataWithNotify(x, y, z, Blocks.id.torchRedstoneActive, world.getBlockMetadata(x, y, z));
    }
}

/// java: BlockRedstoneTorch.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockRedstoneTorch, world: *World, x: i32, y: i32, z: i32, id: i32) void {
    oop.super(BlockRedstoneTorch, "onNeighborBlockChange", self, .{ world, x, y, z, id });
    world.scheduleBlockUpdate(x, y, z, self.base.base.block_id, self.tickRate());
}

/// java: BlockRedstoneTorch.isIndirectlyPoweringTo(LWorld;IIII)Z
pub fn isIndirectlyPoweringTo(self: *BlockRedstoneTorch, world: *World, x: i32, y: i32, z: i32, face: i32) bool {
    return if (face == 0) self.isPoweringTo(world.blockAccess(), x, y, z, face) else false;
}

/// java: BlockRedstoneTorch.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockRedstoneTorch, _: i32, _: *java.Random) i32 {
    return Blocks.id.torchRedstoneActive;
}

/// java: BlockRedstoneTorch.canProvidePower()Z
pub fn canProvidePower(_: *BlockRedstoneTorch) bool {
    return true;
}

/// java: BlockRedstoneTorch.randomDisplayTick(LWorld;IIILjava/util/Random;)V
pub fn randomDisplayTick(self: *BlockRedstoneTorch, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    if (self.torch_active) {
        const meta = world.getBlockMetadata(x, y, z);
        const px = @as(f64, @as(f32, @floatFromInt(x)) + 0.5) + @as(f64, rand.nextFloat() - 0.5) * 0.2;
        const py = @as(f64, @as(f32, @floatFromInt(y)) + 0.7) + @as(f64, rand.nextFloat() - 0.5) * 0.2;
        const pz = @as(f64, @as(f32, @floatFromInt(z)) + 0.5) + @as(f64, rand.nextFloat() - 0.5) * 0.2;
        const rise: f64 = @as(f32, 0.22);
        const lean: f64 = @as(f32, 0.27);
        if (meta == 1) {
            world.spawnParticle("reddust", px - lean, py + rise, pz, 0.0, 0.0, 0.0);
        } else if (meta == 2) {
            world.spawnParticle("reddust", px + lean, py + rise, pz, 0.0, 0.0, 0.0);
        } else if (meta == 3) {
            world.spawnParticle("reddust", px, py + rise, pz - lean, 0.0, 0.0, 0.0);
        } else if (meta == 4) {
            world.spawnParticle("reddust", px, py + rise, pz + lean, 0.0, 0.0, 0.0);
        } else {
            world.spawnParticle("reddust", px, py, pz, 0.0, 0.0, 0.0);
        }
    }
}
