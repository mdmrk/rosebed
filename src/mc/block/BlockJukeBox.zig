const std = @import("std");

const oop = @import("java").oop;

const EntityItem = @import("../entity/EntityItem.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const ItemStack = @import("../item/ItemStack.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const BlockContainer = @import("BlockContainer.zig");
const Material = @import("Material.zig");
const TileEntityRecordPlayer = @import("TileEntityRecordPlayer.zig");

const TileEntity = IBlockAccess.TileEntity;

const BlockJukeBox = @This();

pub const Base = BlockContainer;

base: BlockContainer,

/// java: BlockJukeBox.<init>(II)V
pub fn init(self: *BlockJukeBox, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.wood);
}

/// java: BlockJukeBox.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockJukeBox, face: i32) i32 {
    return self.base.base.block_index_in_texture +% @as(i32, if (face == 1) 1 else 0);
}

/// java: BlockJukeBox.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(self: *BlockJukeBox, world: *World, x: i32, y: i32, z: i32, _: *EntityPlayer) bool {
    if (world.getBlockMetadata(x, y, z) == 0) {
        return false;
    } else {
        self.popRecord(world, x, y, z);
        return true;
    }
}

/// java: BlockJukeBox.ejectRecord(LWorld;IIII)V
pub fn ejectRecord(_: *BlockJukeBox, world: *World, x: i32, y: i32, z: i32, record: i32) void {
    if (!world.isMultiplayerWorld()) {
        const tile = oop.cast(TileEntityRecordPlayer, world.getBlockTileEntity(x, y, z).?);
        tile.record = record;
        tile.base.onInventoryChanged();
        world.setBlockMetadataWithNotify(x, y, z, 1);
    }
}

/// java: BlockJukeBox.func_28038_b_(LWorld;III)V
pub fn popRecord(_: *BlockJukeBox, world: *World, x: i32, y: i32, z: i32) void {
    if (!world.isMultiplayerWorld()) {
        const tile = oop.cast(TileEntityRecordPlayer, world.getBlockTileEntity(x, y, z).?);
        const record = tile.record;
        if (record != 0) {
            world.playAuxSFX(1005, x, y, z, 0);
            world.playRecord(null, x, y, z);
            tile.record = 0;
            tile.base.onInventoryChanged();
            world.setBlockMetadataWithNotify(x, y, z, 0);
            const spread: f32 = 0.7;
            const dx: f64 = @as(f64, world.rand.nextFloat() * spread) + @as(f64, @as(f32, 1.0) - spread) * 0.5;
            const dy: f64 = @as(f64, world.rand.nextFloat() * spread) + @as(f64, @as(f32, 1.0) - spread) * 0.2 + 0.6;
            const dz: f64 = @as(f64, world.rand.nextFloat() * spread) + @as(f64, @as(f32, 1.0) - spread) * 0.5;
            const item = EntityItem.create(world, @as(f64, @floatFromInt(x)) + dx, @as(f64, @floatFromInt(y)) + dy, @as(f64, @floatFromInt(z)) + dz, ItemStack.init(record, 1, 0));
            item.delay_before_can_pickup = 10;
            _ = world.entityJoinedWorld(&item.base);
        }
    }
}

/// java: BlockJukeBox.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(self: *BlockJukeBox, world: *World, x: i32, y: i32, z: i32) void {
    self.popRecord(world, x, y, z);
    oop.super(BlockJukeBox, "onBlockRemoval", self, .{ world, x, y, z });
}

/// java: BlockJukeBox.dropBlockAsItemWithChance(LWorld;IIIIF)V
pub fn dropBlockAsItemWithChance(self: *BlockJukeBox, world: *World, x: i32, y: i32, z: i32, meta: i32, chance: f32) void {
    if (!world.isMultiplayerWorld()) {
        oop.super(BlockJukeBox, "dropBlockAsItemWithChance", self, .{ world, x, y, z, meta, chance });
    }
}

/// java: BlockJukeBox.getBlockEntity()LTileEntity;
pub fn getBlockEntity(_: *BlockJukeBox) ?*TileEntity {
    const tile = TileEntityRecordPlayer.init(std.heap.smp_allocator) catch @panic("OOM");
    return &tile.base;
}
