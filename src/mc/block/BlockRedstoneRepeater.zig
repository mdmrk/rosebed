const java = @import("java");
const oop = java.oop;

const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Items = @import("../item/Items.zig");
const MathHelper = @import("../util/MathHelper.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockRedstoneRepeater = @This();

pub const Base = Block;

base: Block,
is_repeater_powered: bool,

/// java: BlockRedstoneRepeater.<clinit>()V
pub const torch_offsets = [_]f64{ -0.0625, 1.0 / 16.0, 0.1875, 0.3125 };
const delay_ticks = [_]i32{ 1, 2, 3, 4 };

/// java: BlockRedstoneRepeater.<init>(IZ)V
pub fn init(self: *BlockRedstoneRepeater, kind: Block.Kind, id: i32, powered: bool) void {
    self.base.initWithTexture(kind, id, 6, Material.circuits);
    self.is_repeater_powered = powered;
    self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 2.0 / 16.0, 1.0);
}

/// java: BlockRedstoneRepeater.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockRedstoneRepeater) bool {
    return false;
}

/// java: BlockRedstoneRepeater.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(self: *BlockRedstoneRepeater, world: *World, x: i32, y: i32, z: i32) bool {
    return if (!world.isBlockNormalCube(x, y -% 1, z)) false else oop.super(BlockRedstoneRepeater, "canPlaceBlockAt", self, .{ world, x, y, z });
}

/// java: BlockRedstoneRepeater.canBlockStay(LWorld;III)Z
pub fn canBlockStay(self: *BlockRedstoneRepeater, world: *World, x: i32, y: i32, z: i32) bool {
    return if (!world.isBlockNormalCube(x, y -% 1, z)) false else oop.super(BlockRedstoneRepeater, "canBlockStay", self, .{ world, x, y, z });
}

/// java: BlockRedstoneRepeater.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockRedstoneRepeater, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    const meta = world.getBlockMetadata(x, y, z);
    const powered = self.isInputPowered(world, x, y, z, meta);
    if (self.is_repeater_powered and !powered) {
        _ = world.setBlockAndMetadataWithNotify(x, y, z, Blocks.id.redstoneRepeaterIdle, meta);
    } else if (!self.is_repeater_powered) {
        _ = world.setBlockAndMetadataWithNotify(x, y, z, Blocks.id.redstoneRepeaterActive, meta);
        if (!powered) {
            const setting = (meta & 12) >> 2;
            world.scheduleBlockUpdate(x, y, z, Blocks.id.redstoneRepeaterActive, delay_ticks[@intCast(setting)] *% 2);
        }
    }
}

/// java: BlockRedstoneRepeater.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockRedstoneRepeater, face: i32, _: i32) i32 {
    if (face == 0) {
        return if (self.is_repeater_powered) 99 else 115;
    }

    if (face == 1) {
        return if (self.is_repeater_powered) 147 else 131;
    }

    return 5;
}

/// java: BlockRedstoneRepeater.shouldSideBeRendered(LIBlockAccess;IIII)Z
pub fn shouldSideBeRendered(_: *BlockRedstoneRepeater, _: IBlockAccess, _: i32, _: i32, _: i32, face: i32) bool {
    return face != 0 and face != 1;
}

/// java: BlockRedstoneRepeater.getRenderType()I
pub fn getRenderType(_: *BlockRedstoneRepeater) i32 {
    return 15;
}

/// java: BlockRedstoneRepeater.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockRedstoneRepeater, face: i32) i32 {
    return self.getBlockTextureFromSideAndMetadata(face, 0);
}

/// java: BlockRedstoneRepeater.isIndirectlyPoweringTo(LWorld;IIII)Z
pub fn isIndirectlyPoweringTo(self: *BlockRedstoneRepeater, world: *World, x: i32, y: i32, z: i32, face: i32) bool {
    return self.isPoweringTo(world.blockAccess(), x, y, z, face);
}

/// java: BlockRedstoneRepeater.isPoweringTo(LIBlockAccess;IIII)Z
pub fn isPoweringTo(self: *BlockRedstoneRepeater, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) bool {
    if (!self.is_repeater_powered) {
        return false;
    } else {
        const dir = access.getBlockMetadata(x, y, z) & 3;
        return if (dir == 0 and face == 3) true else if (dir == 1 and face == 4) true else if (dir == 2 and face == 2) true else dir == 3 and face == 5;
    }
}

/// java: BlockRedstoneRepeater.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockRedstoneRepeater, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    if (!self.canBlockStay(world, x, y, z)) {
        self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
        _ = world.setBlockWithNotify(x, y, z, 0);
    } else {
        const meta = world.getBlockMetadata(x, y, z);
        const powered = self.isInputPowered(world, x, y, z, meta);
        const setting = (meta & 12) >> 2;
        if (self.is_repeater_powered and !powered) {
            world.scheduleBlockUpdate(x, y, z, self.base.block_id, delay_ticks[@intCast(setting)] *% 2);
        } else if (!self.is_repeater_powered and powered) {
            world.scheduleBlockUpdate(x, y, z, self.base.block_id, delay_ticks[@intCast(setting)] *% 2);
        }
    }
}

// Server name: func_22012_g.
/// java: BlockRedstoneRepeater.func_22022_g(LWorld;IIII)Z
fn isInputPowered(_: *BlockRedstoneRepeater, world: *World, x: i32, y: i32, z: i32, meta: i32) bool {
    return switch (meta & 3) {
        0 => world.isBlockIndirectlyProvidingPowerTo(x, y, z +% 1, 3) or (world.getBlockId(x, y, z +% 1) == Blocks.id.redstoneWire and world.getBlockMetadata(x, y, z +% 1) > 0),
        1 => world.isBlockIndirectlyProvidingPowerTo(x -% 1, y, z, 4) or (world.getBlockId(x -% 1, y, z) == Blocks.id.redstoneWire and world.getBlockMetadata(x -% 1, y, z) > 0),
        2 => world.isBlockIndirectlyProvidingPowerTo(x, y, z -% 1, 2) or (world.getBlockId(x, y, z -% 1) == Blocks.id.redstoneWire and world.getBlockMetadata(x, y, z -% 1) > 0),
        3 => world.isBlockIndirectlyProvidingPowerTo(x +% 1, y, z, 5) or (world.getBlockId(x +% 1, y, z) == Blocks.id.redstoneWire and world.getBlockMetadata(x +% 1, y, z) > 0),
        else => false,
    };
}

/// java: BlockRedstoneRepeater.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(_: *BlockRedstoneRepeater, world: *World, x: i32, y: i32, z: i32, _: *EntityPlayer) bool {
    const meta = world.getBlockMetadata(x, y, z);
    var setting = (meta & 12) >> 2;
    setting = java.int.ishl(setting +% 1, 2) & 12;
    world.setBlockMetadataWithNotify(x, y, z, setting | (meta & 3));
    return true;
}

/// java: BlockRedstoneRepeater.canProvidePower()Z
pub fn canProvidePower(_: *BlockRedstoneRepeater) bool {
    return false;
}

/// java: BlockRedstoneRepeater.onBlockPlacedBy(LWorld;IIILEntityLiving;)V
pub fn onBlockPlacedBy(self: *BlockRedstoneRepeater, world: *World, x: i32, y: i32, z: i32, entity: *EntityLiving) void {
    const yaw = entity.base.rotation_yaw * @as(f32, 4.0) / @as(f32, 360.0);
    const dir = @rem((MathHelper.floorDouble(@as(f64, yaw) + 0.5) & 3) +% 2, 4);
    world.setBlockMetadataWithNotify(x, y, z, dir);
    const powered = self.isInputPowered(world, x, y, z, dir);
    if (powered) {
        world.scheduleBlockUpdate(x, y, z, self.base.block_id, 1);
    }
}

/// java: BlockRedstoneRepeater.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockRedstoneRepeater, world: *World, x: i32, y: i32, z: i32) void {
    const id = self.base.block_id;
    world.notifyBlocksOfNeighborChange(x +% 1, y, z, id);
    world.notifyBlocksOfNeighborChange(x -% 1, y, z, id);
    world.notifyBlocksOfNeighborChange(x, y, z +% 1, id);
    world.notifyBlocksOfNeighborChange(x, y, z -% 1, id);
    world.notifyBlocksOfNeighborChange(x, y -% 1, z, id);
    world.notifyBlocksOfNeighborChange(x, y +% 1, z, id);
}

/// java: BlockRedstoneRepeater.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockRedstoneRepeater) bool {
    return false;
}

/// java: BlockRedstoneRepeater.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockRedstoneRepeater, _: i32, _: *java.Random) i32 {
    return Items.id.redstoneRepeater;
}

/// java: BlockRedstoneRepeater.randomDisplayTick(LWorld;IIILjava/util/Random;)V
pub fn randomDisplayTick(self: *BlockRedstoneRepeater, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    if (self.is_repeater_powered) {
        const meta = world.getBlockMetadata(x, y, z);
        const px = @as(f64, @as(f32, @floatFromInt(x)) + 0.5) + @as(f64, rand.nextFloat() - 0.5) * 0.2;
        const py = @as(f64, @as(f32, @floatFromInt(y)) + 0.4) + @as(f64, rand.nextFloat() - 0.5) * 0.2;
        const pz = @as(f64, @as(f32, @floatFromInt(z)) + 0.5) + @as(f64, rand.nextFloat() - 0.5) * 0.2;
        var dx: f64 = 0.0;
        var dz: f64 = 0.0;
        if (rand.nextIntBound(2) == 0) {
            switch (meta & 3) {
                0 => dz = -0.3125,
                1 => dx = 0.3125,
                2 => dz = 0.3125,
                3 => dx = -0.3125,
                else => {},
            }
        } else {
            const setting: usize = @intCast((meta & 12) >> 2);
            switch (meta & 3) {
                0 => dz = torch_offsets[setting],
                1 => dx = -torch_offsets[setting],
                2 => dz = -torch_offsets[setting],
                3 => dx = torch_offsets[setting],
                else => {},
            }
        }

        world.spawnParticle("reddust", px + dx, py, pz + dz, 0.0, 0.0, 0.0);
    }
}
