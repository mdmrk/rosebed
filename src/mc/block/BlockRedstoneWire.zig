const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Items = @import("../item/Items.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const ChunkPosition = @import("../util/ChunkPosition.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockRedstoneWire = @This();

pub const Base = Block;

const ChunkPositionContext = struct {
    pub fn hashCode(position: ChunkPosition) i32 {
        return position.hashCode();
    }

    pub fn equals(a: ChunkPosition, b: ChunkPosition) bool {
        return a.equals(b);
    }
};

// TODO(port: BlockRedstoneWire): ModelBed is not ported; this is its field_22279_b.
const model_bed_field_22279_b = [_]i32{ 2, 3, 0, 1 };

base: Block,
wires_provide_power: bool,
// The blocks to notify, in the iteration order of Java's HashSet.
pending_notifications: java.HashSet(ChunkPosition, ChunkPositionContext),

/// java: BlockRedstoneWire.<init>(II)V
pub fn init(self: *BlockRedstoneWire, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.circuits);
    self.wires_provide_power = true;
    self.pending_notifications = .empty;
    self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0 / 16.0, 1.0);
}

/// java: BlockRedstoneWire.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockRedstoneWire, _: i32, _: i32) i32 {
    return self.base.block_index_in_texture;
}

/// java: BlockRedstoneWire.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockRedstoneWire, _: *World, _: i32, _: i32, _: i32) ?*AxisAlignedBB {
    return null;
}

/// java: BlockRedstoneWire.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockRedstoneWire) bool {
    return false;
}

/// java: BlockRedstoneWire.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockRedstoneWire) bool {
    return false;
}

/// java: BlockRedstoneWire.getRenderType()I
pub fn getRenderType(_: *BlockRedstoneWire) i32 {
    return 5;
}

/// java: BlockRedstoneWire.colorMultiplier(LIBlockAccess;III)I
pub fn colorMultiplier(_: *BlockRedstoneWire, _: IBlockAccess, _: i32, _: i32, _: i32) i32 {
    return 8388608;
}

/// java: BlockRedstoneWire.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(_: *BlockRedstoneWire, world: *World, x: i32, y: i32, z: i32) bool {
    return world.isBlockNormalCube(x, y -% 1, z);
}

/// java: BlockRedstoneWire.updateAndPropagateCurrentStrength(LWorld;III)V
fn updateAndPropagateCurrentStrength(self: *BlockRedstoneWire, world: *World, x: i32, y: i32, z: i32) void {
    self.calculateCurrentChanges(world, x, y, z, x, y, z);
    const gpa = std.heap.smp_allocator;
    var positions: std.ArrayList(ChunkPosition) = .empty;
    defer positions.deinit(gpa);
    var iterator = self.pending_notifications.iterator();
    while (iterator.next()) |node| {
        positions.append(gpa, node.key) catch @panic("OOM");
    }
    self.pending_notifications.clear(gpa);

    for (positions.items) |position| {
        world.notifyBlocksOfNeighborChange(position.x, position.y, position.z, self.base.block_id);
    }
}

// Server name: func_21031_a.
/// java: BlockRedstoneWire.func_21030_a(LWorld;IIIIII)V
fn calculateCurrentChanges(self: *BlockRedstoneWire, world: *World, x: i32, y: i32, z: i32, from_x: i32, from_y: i32, from_z: i32) void {
    const old_strength = world.getBlockMetadata(x, y, z);
    var strength: i32 = 0;
    self.wires_provide_power = false;
    const powered = world.isBlockIndirectlyGettingPowered(x, y, z);
    self.wires_provide_power = true;

    if (powered) {
        strength = 15;
    } else {
        var i: i32 = 0;
        while (i < 4) : (i +%= 1) {
            var nx = x;
            var nz = z;
            if (i == 0) {
                nx = x -% 1;
            }

            if (i == 1) {
                nx +%= 1;
            }

            if (i == 2) {
                nz = z -% 1;
            }

            if (i == 3) {
                nz +%= 1;
            }

            if (nx != from_x or y != from_y or nz != from_z) {
                strength = self.getMaxCurrentStrength(world, nx, y, nz, strength);
            }

            if (world.isBlockNormalCube(nx, y, nz) and !world.isBlockNormalCube(x, y +% 1, z)) {
                if (nx != from_x or y +% 1 != from_y or nz != from_z) {
                    strength = self.getMaxCurrentStrength(world, nx, y +% 1, nz, strength);
                }
            } else if (!world.isBlockNormalCube(nx, y, nz) and (nx != from_x or y -% 1 != from_y or nz != from_z)) {
                strength = self.getMaxCurrentStrength(world, nx, y -% 1, nz, strength);
            }
        }

        if (strength > 0) {
            strength -%= 1;
        } else {
            strength = 0;
        }
    }

    if (old_strength != strength) {
        world.editing_blocks = true;
        world.setBlockMetadataWithNotify(x, y, z, strength);
        world.markBlocksDirty(x, y, z, x, y, z);
        world.editing_blocks = false;

        var i: i32 = 0;
        while (i < 4) : (i +%= 1) {
            var nx = x;
            var nz = z;
            var ny = y -% 1;
            if (i == 0) {
                nx = x -% 1;
            }

            if (i == 1) {
                nx +%= 1;
            }

            if (i == 2) {
                nz = z -% 1;
            }

            if (i == 3) {
                nz +%= 1;
            }

            if (world.isBlockNormalCube(nx, y, nz)) {
                ny +%= 2;
            }

            var neighbor = self.getMaxCurrentStrength(world, nx, y, nz, -1);
            strength = world.getBlockMetadata(x, y, z);
            if (strength > 0) {
                strength -%= 1;
            }

            if (neighbor >= 0 and neighbor != strength) {
                self.calculateCurrentChanges(world, nx, y, nz, x, y, z);
            }

            neighbor = self.getMaxCurrentStrength(world, nx, ny, nz, -1);
            strength = world.getBlockMetadata(x, y, z);
            if (strength > 0) {
                strength -%= 1;
            }

            if (neighbor >= 0 and neighbor != strength) {
                self.calculateCurrentChanges(world, nx, ny, nz, x, y, z);
            }
        }

        if (old_strength == 0 or strength == 0) {
            self.addPendingNotification(x, y, z);
            self.addPendingNotification(x -% 1, y, z);
            self.addPendingNotification(x +% 1, y, z);
            self.addPendingNotification(x, y -% 1, z);
            self.addPendingNotification(x, y +% 1, z);
            self.addPendingNotification(x, y, z -% 1);
            self.addPendingNotification(x, y, z +% 1);
        }
    }
}

fn addPendingNotification(self: *BlockRedstoneWire, x: i32, y: i32, z: i32) void {
    _ = self.pending_notifications.add(std.heap.smp_allocator, ChunkPosition.init(x, y, z)) catch @panic("OOM");
}

/// java: BlockRedstoneWire.notifyWireNeighborsOfNeighborChange(LWorld;III)V
fn notifyWireNeighborsOfNeighborChange(self: *BlockRedstoneWire, world: *World, x: i32, y: i32, z: i32) void {
    const id = self.base.block_id;
    if (world.getBlockId(x, y, z) == id) {
        world.notifyBlocksOfNeighborChange(x, y, z, id);
        world.notifyBlocksOfNeighborChange(x -% 1, y, z, id);
        world.notifyBlocksOfNeighborChange(x +% 1, y, z, id);
        world.notifyBlocksOfNeighborChange(x, y, z -% 1, id);
        world.notifyBlocksOfNeighborChange(x, y, z +% 1, id);
        world.notifyBlocksOfNeighborChange(x, y -% 1, z, id);
        world.notifyBlocksOfNeighborChange(x, y +% 1, z, id);
    }
}

/// java: BlockRedstoneWire.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockRedstoneWire, world: *World, x: i32, y: i32, z: i32) void {
    oop.super(BlockRedstoneWire, "onBlockAdded", self, .{ world, x, y, z });
    if (!world.isMultiplayerWorld()) {
        self.updateAndPropagateCurrentStrength(world, x, y, z);
        world.notifyBlocksOfNeighborChange(x, y +% 1, z, self.base.block_id);
        world.notifyBlocksOfNeighborChange(x, y -% 1, z, self.base.block_id);
        self.notifyWireNeighborsOfNeighborChange(world, x -% 1, y, z);
        self.notifyWireNeighborsOfNeighborChange(world, x +% 1, y, z);
        self.notifyWireNeighborsOfNeighborChange(world, x, y, z -% 1);
        self.notifyWireNeighborsOfNeighborChange(world, x, y, z +% 1);
        self.notifySteppedWireNeighbors(world, x, y, z);
    }
}

/// java: BlockRedstoneWire.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(self: *BlockRedstoneWire, world: *World, x: i32, y: i32, z: i32) void {
    oop.super(BlockRedstoneWire, "onBlockRemoval", self, .{ world, x, y, z });
    if (!world.isMultiplayerWorld()) {
        world.notifyBlocksOfNeighborChange(x, y +% 1, z, self.base.block_id);
        world.notifyBlocksOfNeighborChange(x, y -% 1, z, self.base.block_id);
        self.updateAndPropagateCurrentStrength(world, x, y, z);
        self.notifyWireNeighborsOfNeighborChange(world, x -% 1, y, z);
        self.notifyWireNeighborsOfNeighborChange(world, x +% 1, y, z);
        self.notifyWireNeighborsOfNeighborChange(world, x, y, z -% 1);
        self.notifyWireNeighborsOfNeighborChange(world, x, y, z +% 1);
        self.notifySteppedWireNeighbors(world, x, y, z);
    }
}

// The tail that onBlockAdded and onBlockRemoval repeat in Java.
fn notifySteppedWireNeighbors(self: *BlockRedstoneWire, world: *World, x: i32, y: i32, z: i32) void {
    if (world.isBlockNormalCube(x -% 1, y, z)) {
        self.notifyWireNeighborsOfNeighborChange(world, x -% 1, y +% 1, z);
    } else {
        self.notifyWireNeighborsOfNeighborChange(world, x -% 1, y -% 1, z);
    }

    if (world.isBlockNormalCube(x +% 1, y, z)) {
        self.notifyWireNeighborsOfNeighborChange(world, x +% 1, y +% 1, z);
    } else {
        self.notifyWireNeighborsOfNeighborChange(world, x +% 1, y -% 1, z);
    }

    if (world.isBlockNormalCube(x, y, z -% 1)) {
        self.notifyWireNeighborsOfNeighborChange(world, x, y +% 1, z -% 1);
    } else {
        self.notifyWireNeighborsOfNeighborChange(world, x, y -% 1, z -% 1);
    }

    if (world.isBlockNormalCube(x, y, z +% 1)) {
        self.notifyWireNeighborsOfNeighborChange(world, x, y +% 1, z +% 1);
    } else {
        self.notifyWireNeighborsOfNeighborChange(world, x, y -% 1, z +% 1);
    }
}

/// java: BlockRedstoneWire.getMaxCurrentStrength(LWorld;IIII)I
fn getMaxCurrentStrength(self: *BlockRedstoneWire, world: *World, x: i32, y: i32, z: i32, strength: i32) i32 {
    if (world.getBlockId(x, y, z) != self.base.block_id) {
        return strength;
    } else {
        const meta = world.getBlockMetadata(x, y, z);
        return if (meta > strength) meta else strength;
    }
}

/// java: BlockRedstoneWire.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockRedstoneWire, world: *World, x: i32, y: i32, z: i32, id: i32) void {
    if (!world.isMultiplayerWorld()) {
        const meta = world.getBlockMetadata(x, y, z);
        const can_place = oop.virtual(BlockRedstoneWire, "canPlaceBlockAt", self, .{ world, x, y, z });
        if (!can_place) {
            self.base.dropBlockAsItem(world, x, y, z, meta);
            _ = world.setBlockWithNotify(x, y, z, 0);
        } else {
            self.updateAndPropagateCurrentStrength(world, x, y, z);
        }

        oop.super(BlockRedstoneWire, "onNeighborBlockChange", self, .{ world, x, y, z, id });
    }
}

/// java: BlockRedstoneWire.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockRedstoneWire, _: i32, _: *java.Random) i32 {
    return Items.id.redstone;
}

/// java: BlockRedstoneWire.isIndirectlyPoweringTo(LWorld;IIII)Z
pub fn isIndirectlyPoweringTo(self: *BlockRedstoneWire, world: *World, x: i32, y: i32, z: i32, face: i32) bool {
    return if (!self.wires_provide_power) false else oop.virtual(BlockRedstoneWire, "isPoweringTo", self, .{ world.blockAccess(), x, y, z, face });
}

/// java: BlockRedstoneWire.isPoweringTo(LIBlockAccess;IIII)Z
pub fn isPoweringTo(self: *BlockRedstoneWire, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) bool {
    if (!self.wires_provide_power) {
        return false;
    } else if (access.getBlockMetadata(x, y, z) == 0) {
        return false;
    } else if (face == 1) {
        return true;
    } else {
        var west = isPowerProviderOrWire(access, x -% 1, y, z, 1) or (!access.isBlockNormalCube(x -% 1, y, z) and isPowerProviderOrWire(access, x -% 1, y -% 1, z, -1));
        var east = isPowerProviderOrWire(access, x +% 1, y, z, 3) or (!access.isBlockNormalCube(x +% 1, y, z) and isPowerProviderOrWire(access, x +% 1, y -% 1, z, -1));
        var north = isPowerProviderOrWire(access, x, y, z -% 1, 2) or (!access.isBlockNormalCube(x, y, z -% 1) and isPowerProviderOrWire(access, x, y -% 1, z -% 1, -1));
        var south = isPowerProviderOrWire(access, x, y, z +% 1, 0) or (!access.isBlockNormalCube(x, y, z +% 1) and isPowerProviderOrWire(access, x, y -% 1, z +% 1, -1));
        if (!access.isBlockNormalCube(x, y +% 1, z)) {
            if (access.isBlockNormalCube(x -% 1, y, z) and isPowerProviderOrWire(access, x -% 1, y +% 1, z, -1)) {
                west = true;
            }

            if (access.isBlockNormalCube(x +% 1, y, z) and isPowerProviderOrWire(access, x +% 1, y +% 1, z, -1)) {
                east = true;
            }

            if (access.isBlockNormalCube(x, y, z -% 1) and isPowerProviderOrWire(access, x, y +% 1, z -% 1, -1)) {
                north = true;
            }

            if (access.isBlockNormalCube(x, y, z +% 1) and isPowerProviderOrWire(access, x, y +% 1, z +% 1, -1)) {
                south = true;
            }
        }

        return if (!north and !east and !west and !south and face >= 2 and face <= 5) true else if (face == 2 and north and !west and !east) true else if (face == 3 and south and !west and !east) true else if (face == 4 and west and !north and !south) true else face == 5 and east and !north and !south;
    }
}

/// java: BlockRedstoneWire.canProvidePower()Z
pub fn canProvidePower(self: *BlockRedstoneWire) bool {
    return self.wires_provide_power;
}

/// java: BlockRedstoneWire.randomDisplayTick(LWorld;IIILjava/util/Random;)V
pub fn randomDisplayTick(_: *BlockRedstoneWire, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    const meta = world.getBlockMetadata(x, y, z);
    if (meta > 0) {
        const px = @as(f64, @floatFromInt(x)) + 0.5 + (@as(f64, rand.nextFloat()) - 0.5) * 0.2;
        const py: f64 = @as(f32, @floatFromInt(y)) + @as(f32, 1.0 / 16.0);
        const pz = @as(f64, @floatFromInt(z)) + 0.5 + (@as(f64, rand.nextFloat()) - 0.5) * 0.2;
        const level = @as(f32, @floatFromInt(meta)) / 15.0;
        var red = level * 0.6 + 0.4;
        if (meta == 0) {
            red = 0.0;
        }

        var green = level * level * 0.7 - 0.5;
        var blue = level * level * 0.6 - 0.7;
        if (green < 0.0) {
            green = 0.0;
        }

        if (blue < 0.0) {
            blue = 0.0;
        }

        world.spawnParticle("reddust", px, py, pz, red, green, blue);
    }
}

/// java: BlockRedstoneWire.isPowerProviderOrWire(LIBlockAccess;IIII)Z
pub fn isPowerProviderOrWire(access: IBlockAccess, x: i32, y: i32, z: i32, direction: i32) bool {
    const id = access.getBlockId(x, y, z);
    if (id == Blocks.id.redstoneWire) {
        return true;
    } else if (id == 0) {
        return false;
    } else if (oop.virtual(Block, "canProvidePower", Block.blocksList[@intCast(id)].?, .{})) {
        return true;
    } else if (id != Blocks.id.redstoneRepeaterIdle and id != Blocks.id.redstoneRepeaterActive) {
        return false;
    } else {
        const meta = access.getBlockMetadata(x, y, z);
        return direction == model_bed_field_22279_b[@intCast(meta & 3)];
    }
}
