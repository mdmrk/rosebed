const java = @import("java");
const oop = java.oop;

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Items = @import("../item/Items.zig");
const ChunkCoordinates = @import("../util/ChunkCoordinates.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockBed = @This();

pub const Base = Block;

base: Block,

/// java: BlockBed.<clinit>()V
pub const head_block_to_foot_block_map = [4][2]i32{ .{ 0, 1 }, .{ -1, 0 }, .{ 0, -1 }, .{ 1, 0 } };

// TODO(port: models) ModelBed.bedDirection.
const bed_direction = [4][6]i32{
    .{ 1, 0, 3, 2, 5, 4 },
    .{ 1, 0, 5, 4, 2, 3 },
    .{ 1, 0, 2, 3, 4, 5 },
    .{ 1, 0, 4, 5, 3, 2 },
};

/// java: BlockBed.<init>(I)V
pub fn init(self: *BlockBed, kind: Block.Kind, id: i32) void {
    self.base.initWithTexture(kind, id, 134, Material.cloth);
    self.setBounds();
}

/// java: BlockBed.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(self: *BlockBed, world: *World, x_in: i32, y: i32, z_in: i32, player: *EntityPlayer) bool {
    var x = x_in;
    var z = z_in;
    if (world.isMultiplayerWorld()) {
        return true;
    } else {
        var meta = world.getBlockMetadata(x, y, z);
        if (!isBlockFootOfBed(meta)) {
            const dir: usize = @intCast(getDirectionFromMetadata(meta));
            x +%= head_block_to_foot_block_map[dir][0];
            z +%= head_block_to_foot_block_map[dir][1];
            if (world.getBlockId(x, y, z) != self.base.block_id) {
                return true;
            }

            meta = world.getBlockMetadata(x, y, z);
        }

        if (!world.canRespawnHere()) {
            // Java also averages the positions of both halves into doubles it never reads.
            _ = world.setBlockWithNotify(x, y, z, 0);
            const dir: usize = @intCast(getDirectionFromMetadata(meta));
            x +%= head_block_to_foot_block_map[dir][0];
            z +%= head_block_to_foot_block_map[dir][1];
            if (world.getBlockId(x, y, z) == self.base.block_id) {
                _ = world.setBlockWithNotify(x, y, z, 0);
            }

            oop.virtual(World, "newExplosion", world, .{ null, @as(f32, @floatFromInt(x)) + 0.5, @as(f32, @floatFromInt(y)) + 0.5, @as(f32, @floatFromInt(z)) + 0.5, 5.0, true });
            return true;
        } else {
            if (isBedOccupied(meta)) {
                var sleeper: ?*EntityPlayer = null;

                for (world.playerEntities()) |other| {
                    if (other.isPlayerSleeping()) {
                        const bed = other.bed_chunk_coordinates.?;
                        if (bed.x == x and bed.y == y and bed.z == z) {
                            sleeper = other;
                        }
                    }
                }

                if (sleeper != null) {
                    oop.virtual(EntityPlayer, "addChatMessage", player, .{"tile.bed.occupied"});
                    return true;
                }

                setBedOccupied(world, x, y, z, false);
            }

            const status = oop.virtual(EntityPlayer, "sleepInBedAt", player, .{ x, y, z });
            if (status == .ok) {
                setBedOccupied(world, x, y, z, true);
                return true;
            } else {
                if (status == .not_possible_now) {
                    oop.virtual(EntityPlayer, "addChatMessage", player, .{"tile.bed.noSleep"});
                }

                return true;
            }
        }
    }
}

/// java: BlockBed.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockBed, face: i32, meta: i32) i32 {
    if (face == 0) {
        return Block.blocksList[Blocks.id.planks].?.block_index_in_texture;
    } else {
        const dir = getDirectionFromMetadata(meta);
        const side = bed_direction[@intCast(dir)][@intCast(face)];
        const texture = self.base.block_index_in_texture;
        return if (isBlockFootOfBed(meta))
            (if (side == 2) texture + 2 + 16 else (if (side != 5 and side != 4) texture + 1 else texture + 1 + 16))
        else
            (if (side == 3) texture - 1 + 16 else (if (side != 5 and side != 4) texture else texture + 16));
    }
}

/// java: BlockBed.getRenderType()I (client only)
pub fn getRenderType(_: *BlockBed) i32 {
    return 14;
}

/// java: BlockBed.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockBed) bool {
    return false;
}

/// java: BlockBed.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockBed) bool {
    return false;
}

/// java: BlockBed.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(self: *BlockBed, _: IBlockAccess, _: i32, _: i32, _: i32) void {
    self.setBounds();
}

/// java: BlockBed.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockBed, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    const meta = world.getBlockMetadata(x, y, z);
    const dir: usize = @intCast(getDirectionFromMetadata(meta));
    if (isBlockFootOfBed(meta)) {
        if (world.getBlockId(x -% head_block_to_foot_block_map[dir][0], y, z -% head_block_to_foot_block_map[dir][1]) != self.base.block_id) {
            _ = world.setBlockWithNotify(x, y, z, 0);
        }
    } else if (world.getBlockId(x +% head_block_to_foot_block_map[dir][0], y, z +% head_block_to_foot_block_map[dir][1]) != self.base.block_id) {
        _ = world.setBlockWithNotify(x, y, z, 0);
        if (!world.isMultiplayerWorld()) {
            self.base.dropBlockAsItem(world, x, y, z, meta);
        }
    }
}

/// java: BlockBed.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockBed, meta: i32, _: *java.Random) i32 {
    return if (isBlockFootOfBed(meta)) 0 else Items.id.bed;
}

/// java: BlockBed.setBounds()V
fn setBounds(self: *BlockBed) void {
    self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 9.0 / 16.0, 1.0);
}

/// java: BlockBed.getDirectionFromMetadata(I)I
pub fn getDirectionFromMetadata(meta: i32) i32 {
    return meta & 3;
}

/// java: BlockBed.isBlockFootOfBed(I)Z
pub fn isBlockFootOfBed(meta: i32) bool {
    return (meta & 8) != 0;
}

/// java: BlockBed.isBedOccupied(I)Z
pub fn isBedOccupied(meta: i32) bool {
    return (meta & 4) != 0;
}

/// java: BlockBed.setBedOccupied(LWorld;IIIZ)V
pub fn setBedOccupied(world: *World, x: i32, y: i32, z: i32, occupied: bool) void {
    var meta = world.getBlockMetadata(x, y, z);
    if (occupied) {
        meta |= 4;
    } else {
        meta &= -5;
    }

    world.setBlockMetadataWithNotify(x, y, z, meta);
}

/// java: BlockBed.getNearestEmptyChunkCoordinates(LWorld;IIII)LChunkCoordinates;
pub fn getNearestEmptyChunkCoordinates(world: *World, x: i32, y: i32, z: i32, skip_in: i32) ?ChunkCoordinates {
    var skip = skip_in;
    const meta = world.getBlockMetadata(x, y, z);
    const dir: usize = @intCast(getDirectionFromMetadata(meta));

    var half: i32 = 0;
    while (half <= 1) : (half += 1) {
        const x0 = x -% head_block_to_foot_block_map[dir][0] *% half -% 1;
        const z0 = z -% head_block_to_foot_block_map[dir][1] *% half -% 1;
        const x1 = x0 +% 2;
        const z1 = z0 +% 2;

        var i = x0;
        while (i <= x1) : (i +%= 1) {
            var k = z0;
            while (k <= z1) : (k +%= 1) {
                if (world.isBlockNormalCube(i, y -% 1, k) and world.isAirBlock(i, y, k) and world.isAirBlock(i, y +% 1, k)) {
                    if (skip <= 0) {
                        return ChunkCoordinates.init(i, y, k);
                    }

                    skip -%= 1;
                }
            }
        }
    }

    return null;
}

/// java: BlockBed.dropBlockAsItemWithChance(LWorld;IIIIF)V
pub fn dropBlockAsItemWithChance(self: *BlockBed, world: *World, x: i32, y: i32, z: i32, meta: i32, chance: f32) void {
    if (!isBlockFootOfBed(meta)) {
        oop.super(BlockBed, "dropBlockAsItemWithChance", self, .{ world, x, y, z, meta, chance });
    }
}

/// java: BlockBed.getMobilityFlag()I
pub fn getMobilityFlag(_: *BlockBed) i32 {
    return 1;
}
