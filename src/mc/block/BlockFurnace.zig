const java = @import("java");
const oop = java.oop;

const EntityItem = @import("../entity/EntityItem.zig");
const ItemStack = @import("../item/ItemStack.zig");
const TileEntityFurnace = @import("TileEntityFurnace.zig");

const Block = @import("Block.zig");
const BlockContainer = @import("BlockContainer.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");
const World = @import("../world/World.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const MathHelper = @import("../util/MathHelper.zig");

const TileEntity = IBlockAccess.TileEntity;

const BlockFurnace = @This();

pub const Base = BlockContainer;

base: BlockContainer,
is_active: bool = false,
furnace_rand: java.Random = java.Random.init(0),
pub var keep_furnace_inventory: bool = false;

/// java: BlockFurnace.<clinit>()V
pub fn clinit() void {
    keep_furnace_inventory = false;
}

/// java: BlockFurnace.<init>(IZ)V
pub fn init(self: *BlockFurnace, kind: Block.Kind, id: i32, active: bool) void {
    self.base.init(kind, id, Material.rock);
    self.furnace_rand = .initUnseededOrZero();
    self.is_active = active;
    self.base.base.block_index_in_texture = 45;
}

/// java: BlockFurnace.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockFurnace, _: i32, _: *java.Random) i32 {
    return Blocks.id.stoneOvenIdle;
}

/// java: BlockFurnace.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockFurnace, world: *World, x: i32, y: i32, z: i32) void {
    oop.super(BlockFurnace, "onBlockAdded", self, .{ world, x, y, z });
    self.setDefaultDirection(world, x, y, z);
}

/// java: BlockFurnace.setDefaultDirection(LWorld;III)V
fn setDefaultDirection(_: *BlockFurnace, world: *World, x: i32, y: i32, z: i32) void {
    if (!world.isMultiplayerWorld()) {
        const north = world.getBlockId(x, y, z - 1);
        const south = world.getBlockId(x, y, z + 1);
        const west = world.getBlockId(x - 1, y, z);
        const east = world.getBlockId(x + 1, y, z);
        var meta: i32 = 3;
        if (Block.opaqueCubeLookup[@intCast(north)] and !Block.opaqueCubeLookup[@intCast(south)]) {
            meta = 3;
        }
        if (Block.opaqueCubeLookup[@intCast(south)] and !Block.opaqueCubeLookup[@intCast(north)]) {
            meta = 2;
        }
        if (Block.opaqueCubeLookup[@intCast(west)] and !Block.opaqueCubeLookup[@intCast(east)]) {
            meta = 5;
        }
        if (Block.opaqueCubeLookup[@intCast(east)] and !Block.opaqueCubeLookup[@intCast(west)]) {
            meta = 4;
        }
        world.setBlockMetadataWithNotify(x, y, z, meta);
    }
}

/// java: BlockFurnace.getBlockTexture(LIBlockAccess;IIII)I
pub fn getBlockTexture(self: *BlockFurnace, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) i32 {
    const tex = self.base.base.block_index_in_texture;
    if (face == 1) {
        return tex + 17;
    } else if (face == 0) {
        return tex + 17;
    } else {
        const meta = access.getBlockMetadata(x, y, z);
        return if (face != meta) tex else (if (self.is_active) tex + 16 else tex - 1);
    }
}

/// java: BlockFurnace.randomDisplayTick(LWorld;IIILjava/util/Random;)V
pub fn randomDisplayTick(self: *BlockFurnace, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    if (self.is_active) {
        const meta = world.getBlockMetadata(x, y, z);
        const px = @as(f32, @floatFromInt(x)) + 0.5;
        const py = @as(f32, @floatFromInt(y)) + 0.0 + rand.nextFloat() * 6.0 / 16.0;
        const pz = @as(f32, @floatFromInt(z)) + 0.5;
        const inset: f32 = 0.52;
        const jitter = rand.nextFloat() * 0.6 - 0.3;
        switch (meta) {
            4 => {
                world.spawnParticle("smoke", @as(f64, px - inset), @as(f64, py), @as(f64, pz + jitter), 0.0, 0.0, 0.0);
                world.spawnParticle("flame", @as(f64, px - inset), @as(f64, py), @as(f64, pz + jitter), 0.0, 0.0, 0.0);
            },
            5 => {
                world.spawnParticle("smoke", @as(f64, px + inset), @as(f64, py), @as(f64, pz + jitter), 0.0, 0.0, 0.0);
                world.spawnParticle("flame", @as(f64, px + inset), @as(f64, py), @as(f64, pz + jitter), 0.0, 0.0, 0.0);
            },
            2 => {
                world.spawnParticle("smoke", @as(f64, px + jitter), @as(f64, py), @as(f64, pz - inset), 0.0, 0.0, 0.0);
                world.spawnParticle("flame", @as(f64, px + jitter), @as(f64, py), @as(f64, pz - inset), 0.0, 0.0, 0.0);
            },
            3 => {
                world.spawnParticle("smoke", @as(f64, px + jitter), @as(f64, py), @as(f64, pz + inset), 0.0, 0.0, 0.0);
                world.spawnParticle("flame", @as(f64, px + jitter), @as(f64, py), @as(f64, pz + inset), 0.0, 0.0, 0.0);
            },
            else => {},
        }
    }
}

/// java: BlockFurnace.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockFurnace, face: i32) i32 {
    const tex = self.base.base.block_index_in_texture;
    return switch (face) {
        0, 1 => tex + 17,
        3 => tex - 1,
        else => tex,
    };
}

/// java: BlockFurnace.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(_: *BlockFurnace, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) bool {
    if (world.isMultiplayerWorld()) {
        return true;
    } else {
        const tile = oop.cast(TileEntityFurnace, world.getBlockTileEntity(x, y, z).?);
        oop.virtual(EntityPlayer, "displayGUIFurnace", player, .{tile});
        return true;
    }
}

/// java: BlockFurnace.updateFurnaceBlockState(ZLWorld;III)V
pub fn updateFurnaceBlockState(active: bool, world: *World, x: i32, y: i32, z: i32) void {
    const meta = world.getBlockMetadata(x, y, z);
    const tile = world.getBlockTileEntity(x, y, z);
    keep_furnace_inventory = true;
    if (active) {
        _ = world.setBlockWithNotify(x, y, z, Blocks.id.stoneOvenActive);
    } else {
        _ = world.setBlockWithNotify(x, y, z, Blocks.id.stoneOvenIdle);
    }
    keep_furnace_inventory = false;
    world.setBlockMetadataWithNotify(x, y, z, meta);
    tile.?.func_31004_j();
    world.setBlockTileEntity(x, y, z, tile);
}

/// java: BlockFurnace.getBlockEntity()LTileEntity;
pub fn getBlockEntity(_: *BlockFurnace) ?*TileEntity {
    const tile = TileEntityFurnace.init(java.allocator) catch @panic("OOM");
    return &tile.base;
}

/// java: BlockFurnace.onBlockPlacedBy(LWorld;IIILEntityLiving;)V
pub fn onBlockPlacedBy(_: *BlockFurnace, world: *World, x: i32, y: i32, z: i32, entity: *EntityLiving) void {
    const yaw: f32 = entity.base.rotation_yaw;
    const dir = MathHelper.floorDouble(@as(f64, yaw * 4.0 / 360.0) + 0.5) & 3;
    if (dir == 0) {
        world.setBlockMetadataWithNotify(x, y, z, 2);
    }
    if (dir == 1) {
        world.setBlockMetadataWithNotify(x, y, z, 5);
    }
    if (dir == 2) {
        world.setBlockMetadataWithNotify(x, y, z, 3);
    }
    if (dir == 3) {
        world.setBlockMetadataWithNotify(x, y, z, 4);
    }
}

/// java: BlockFurnace.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(self: *BlockFurnace, world: *World, x: i32, y: i32, z: i32) void {
    if (!keep_furnace_inventory) {
        const var5 = oop.cast(TileEntityFurnace, world.getBlockTileEntity(x, y, z).?);

        var var6: i32 = 0;
        while (var6 < var5.getSizeInventory()) : (var6 += 1) {
            if (var5.getStackInSlot(var6)) |var7| {
                const var8 = self.furnace_rand.nextFloat() * 0.8 + 0.1;
                const var9 = self.furnace_rand.nextFloat() * 0.8 + 0.1;
                const var10 = self.furnace_rand.nextFloat() * 0.8 + 0.1;

                while (var7.stack_size > 0) {
                    var var11 = self.furnace_rand.nextIntBound(21) + 10;
                    if (var11 > var7.stack_size) {
                        var11 = var7.stack_size;
                    }

                    var7.stack_size -%= var11;
                    const var12 = EntityItem.create(world, @as(f64, @as(f32, @floatFromInt(x)) + var8), @as(f64, @as(f32, @floatFromInt(y)) + var9), @as(f64, @as(f32, @floatFromInt(z)) + var10), ItemStack.init(var7.item_id, var11, var7.getItemDamage()));
                    const var13: f32 = 0.05;
                    var12.base.motion_x = @as(f64, @as(f32, @floatCast(self.furnace_rand.nextGaussian())) * var13);
                    var12.base.motion_y = @as(f64, @as(f32, @floatCast(self.furnace_rand.nextGaussian())) * var13 + 0.2);
                    var12.base.motion_z = @as(f64, @as(f32, @floatCast(self.furnace_rand.nextGaussian())) * var13);
                    _ = world.entityJoinedWorld(&var12.base);
                }
            }
        }
    }
    oop.super(BlockFurnace, "onBlockRemoval", self, .{ world, x, y, z });
}
