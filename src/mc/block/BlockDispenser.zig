const java = @import("java");
const oop = java.oop;

const TileEntityDispenser = @import("TileEntityDispenser.zig");

const EntityArrow = @import("../entity/EntityArrow.zig");
const EntityEgg = @import("../entity/EntityEgg.zig");
const EntityItem = @import("../entity/EntityItem.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const EntitySnowball = @import("../entity/EntitySnowball.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const Items = @import("../item/Items.zig");
const ItemStack = @import("../item/ItemStack.zig");
const MathHelper = @import("../util/MathHelper.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const BlockContainer = @import("BlockContainer.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockDispenser = @This();

pub const Base = BlockContainer;
pub const TileEntity = IBlockAccess.TileEntity;

base: BlockContainer,
random: java.Random = .init(0),

/// java: BlockDispenser.<init>(I)V
pub fn init(self: *BlockDispenser, kind: Block.Kind, id: i32) void {
    self.base.init(kind, id, Material.rock);
    self.random = .initUnseededOrZero();
    self.base.base.block_index_in_texture = 45;
}

/// java: BlockDispenser.tickRate()I
pub fn tickRate(_: *BlockDispenser) i32 {
    return 4;
}

/// java: BlockDispenser.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockDispenser, _: i32, _: *java.Random) i32 {
    return Blocks.id.dispenser;
}

/// java: BlockDispenser.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockDispenser, world: *World, x: i32, y: i32, z: i32) void {
    oop.super(BlockDispenser, "onBlockAdded", self, .{ world, x, y, z });
    self.setDispenserDefaultDirection(world, x, y, z);
}

/// java: BlockDispenser.setDispenserDefaultDirection(LWorld;III)V
fn setDispenserDefaultDirection(_: *BlockDispenser, world: *World, x: i32, y: i32, z: i32) void {
    if (!world.isMultiplayerWorld()) {
        const block_id_zm1 = world.getBlockId(x, y, z - 1);
        const block_id_zp1 = world.getBlockId(x, y, z + 1);
        const block_id_xm1 = world.getBlockId(x - 1, y, z);
        const block_id_xp1 = world.getBlockId(x + 1, y, z);
        var meta: i8 = 3;
        if (Block.opaqueCubeLookup[@intCast(block_id_zm1)] and !Block.opaqueCubeLookup[@intCast(block_id_zp1)]) {
            meta = 3;
        }

        if (Block.opaqueCubeLookup[@intCast(block_id_zp1)] and !Block.opaqueCubeLookup[@intCast(block_id_zm1)]) {
            meta = 2;
        }

        if (Block.opaqueCubeLookup[@intCast(block_id_xm1)] and !Block.opaqueCubeLookup[@intCast(block_id_xp1)]) {
            meta = 5;
        }

        if (Block.opaqueCubeLookup[@intCast(block_id_xp1)] and !Block.opaqueCubeLookup[@intCast(block_id_xm1)]) {
            meta = 4;
        }

        world.setBlockMetadataWithNotify(x, y, z, @as(i32, meta));
    }
}

/// java: BlockDispenser.getBlockTexture(LIBlockAccess;IIII)I
pub fn getBlockTexture(self: *BlockDispenser, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) i32 {
    if (face == 1) {
        return self.base.base.block_index_in_texture + 17;
    } else if (face == 0) {
        return self.base.base.block_index_in_texture + 17;
    } else {
        const meta = access.getBlockMetadata(x, y, z);
        return if (face != meta) self.base.base.block_index_in_texture else self.base.base.block_index_in_texture + 1;
    }
}

/// java: BlockDispenser.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockDispenser, face: i32) i32 {
    return switch (face) {
        0, 1 => self.base.base.block_index_in_texture + 17,
        3 => self.base.base.block_index_in_texture + 1,
        else => self.base.base.block_index_in_texture,
    };
}

/// java: BlockDispenser.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(_: *BlockDispenser, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) bool {
    if (world.isMultiplayerWorld()) {
        return true;
    } else {
        const tile = oop.cast(TileEntityDispenser, world.getBlockTileEntity(x, y, z).?);
        oop.virtual(EntityPlayer, "displayGUIDispenser", player, .{tile});
        return true;
    }
}

/// java: BlockDispenser.dispenseItem(LWorld;IIILjava/util/Random;)V
fn dispenseItem(_: *BlockDispenser, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    const meta = world.getBlockMetadata(x, y, z);
    var dir_x: i8 = 0;
    var dir_z: i8 = 0;
    switch (meta) {
        3 => dir_z = 1,
        2 => dir_z = -1,
        5 => dir_x = 1,
        else => dir_x = -1,
    }

    const tile = oop.cast(TileEntityDispenser, world.getBlockTileEntity(x, y, z).?);
    const stack = tile.getRandomStackFromInventory();
    const pos_x: f64 = @as(f64, @floatFromInt(x)) + @as(f64, @floatFromInt(dir_x)) * 0.6 + 0.5;
    const pos_y: f64 = @as(f64, @floatFromInt(y)) + 0.5;
    const pos_z: f64 = @as(f64, @floatFromInt(z)) + @as(f64, @floatFromInt(dir_z)) * 0.6 + 0.5;
    if (stack == null) {
        world.playAuxSFX(1001, x, y, z, 0);
    } else {
        const item_id = stack.?.item_id;
        switch (item_id) {
            Items.id.arrow => {
                const arrow = EntityArrow.initAt(world, pos_x, pos_y, pos_z);
                arrow.setArrowHeading(@floatFromInt(dir_x), @as(f32, 0.1), @floatFromInt(dir_z), 1.1, 6.0);
                arrow.does_arrow_belong_to_player = true;
                _ = world.entityJoinedWorld(&arrow.base);
                world.playAuxSFX(1002, x, y, z, 0);
            },
            Items.id.egg => {
                const egg = EntityEgg.initAt(world, pos_x, pos_y, pos_z);
                egg.setEggHeading(@floatFromInt(dir_x), @as(f32, 0.1), @floatFromInt(dir_z), 1.1, 6.0);
                _ = world.entityJoinedWorld(&egg.base);
                world.playAuxSFX(1002, x, y, z, 0);
            },
            Items.id.snowball => {
                const snowball = EntitySnowball.initAt(world, pos_x, pos_y, pos_z);
                snowball.setSnowballHeading(@floatFromInt(dir_x), @as(f32, 0.1), @floatFromInt(dir_z), 1.1, 6.0);
                _ = world.entityJoinedWorld(&snowball.base);
                world.playAuxSFX(1002, x, y, z, 0);
            },
            else => {
                const entity_item = EntityItem.create(world, pos_x, pos_y - 0.3, pos_z, stack.?.*);
                const spread: f64 = rand.nextDouble() * 0.1 + 0.2;
                entity_item.base.motion_x = @as(f64, @floatFromInt(dir_x)) * spread;
                entity_item.base.motion_y = @as(f64, @as(f32, 0.2));
                entity_item.base.motion_z = @as(f64, @floatFromInt(dir_z)) * spread;
                entity_item.base.motion_x += rand.nextGaussian() * @as(f64, @as(f32, 0.0075)) * 6.0;
                entity_item.base.motion_y += rand.nextGaussian() * @as(f64, @as(f32, 0.0075)) * 6.0;
                entity_item.base.motion_z += rand.nextGaussian() * @as(f64, @as(f32, 0.0075)) * 6.0;
                _ = world.entityJoinedWorld(&entity_item.base);
                world.playAuxSFX(1000, x, y, z, 0);
            },
        }

        world.playAuxSFX(2000, x, y, z, @as(i32, dir_x) + 1 + (@as(i32, dir_z) + 1) * 3);
    }
}

/// java: BlockDispenser.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockDispenser, world: *World, x: i32, y: i32, z: i32, block_id: i32) void {
    if (block_id > 0) {
        if (oop.virtual(Block, "canProvidePower", Block.blocksList[@intCast(block_id)].?, .{})) {
            const powered = world.isBlockIndirectlyGettingPowered(x, y, z) or world.isBlockIndirectlyGettingPowered(x, y + 1, z);
            if (powered) {
                world.scheduleBlockUpdate(x, y, z, self.base.base.block_id, self.tickRate());
            }
        }
    }
}

/// java: BlockDispenser.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockDispenser, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    if (world.isBlockIndirectlyGettingPowered(x, y, z) or world.isBlockIndirectlyGettingPowered(x, y + 1, z)) {
        self.dispenseItem(world, x, y, z, rand);
    }
}

/// java: BlockDispenser.getBlockEntity()LTileEntity;
pub fn getBlockEntity(_: *BlockDispenser) ?*TileEntity {
    const tile = TileEntityDispenser.init(java.allocator) catch @panic("OOM");
    return &tile.base;
}

/// java: BlockDispenser.onBlockPlacedBy(LWorld;IIILEntityLiving;)V
pub fn onBlockPlacedBy(_: *BlockDispenser, world: *World, x: i32, y: i32, z: i32, entity_living: *EntityLiving) void {
    const facing = MathHelper.floorDouble(@as(f64, entity_living.base.rotation_yaw * @as(f32, 4.0) / @as(f32, 360.0)) + 0.5) & 3;
    if (facing == 0) {
        world.setBlockMetadataWithNotify(x, y, z, 2);
    }

    if (facing == 1) {
        world.setBlockMetadataWithNotify(x, y, z, 5);
    }

    if (facing == 2) {
        world.setBlockMetadataWithNotify(x, y, z, 3);
    }

    if (facing == 3) {
        world.setBlockMetadataWithNotify(x, y, z, 4);
    }
}

/// java: BlockDispenser.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(self: *BlockDispenser, world: *World, x: i32, y: i32, z: i32) void {
    const var5 = oop.cast(TileEntityDispenser, world.getBlockTileEntity(x, y, z).?);

    var var6: i32 = 0;
    while (var6 < var5.getSizeInventory()) : (var6 += 1) {
        if (var5.getStackInSlot(var6)) |var7| {
            const var8 = self.random.nextFloat() * 0.8 + 0.1;
            const var9 = self.random.nextFloat() * 0.8 + 0.1;
            const var10 = self.random.nextFloat() * 0.8 + 0.1;

            while (var7.stack_size > 0) {
                var var11 = self.random.nextIntBound(21) + 10;
                if (var11 > var7.stack_size) {
                    var11 = var7.stack_size;
                }

                var7.stack_size -%= var11;
                const var12 = EntityItem.create(world, @as(f64, @as(f32, @floatFromInt(x)) + var8), @as(f64, @as(f32, @floatFromInt(y)) + var9), @as(f64, @as(f32, @floatFromInt(z)) + var10), ItemStack.init(var7.item_id, var11, var7.getItemDamage()));
                const var13: f32 = 0.05;
                var12.base.motion_x = @as(f64, @as(f32, @floatCast(self.random.nextGaussian())) * var13);
                var12.base.motion_y = @as(f64, @as(f32, @floatCast(self.random.nextGaussian())) * var13 + 0.2);
                var12.base.motion_z = @as(f64, @as(f32, @floatCast(self.random.nextGaussian())) * var13);
                _ = world.entityJoinedWorld(&var12.base);
            }
        }
    }
    oop.super(BlockDispenser, "onBlockRemoval", self, .{ world, x, y, z });
}
