const java = @import("java");

const EntityPlayer = @import("../entity/EntityPlayer.zig");
const EntityTNTPrimed = @import("../entity/EntityTNTPrimed.zig");
const ItemStack = @import("../item/ItemStack.zig");
const Items = @import("../item/Items.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const oop = java.oop;

const BlockTNT = @This();

pub const Base = Block;

base: Block,

/// java: BlockTNT.<init>(II)V
pub fn init(self: *BlockTNT, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.tnt);
}

/// java: BlockTNT.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockTNT, face: i32) i32 {
    return if (face == 0) self.base.block_index_in_texture +% 2 else if (face == 1) self.base.block_index_in_texture +% 1 else self.base.block_index_in_texture;
}

/// java: BlockTNT.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockTNT, world: *World, x: i32, y: i32, z: i32) void {
    oop.super(BlockTNT, "onBlockAdded", self, .{ world, x, y, z });
    if (world.isBlockIndirectlyGettingPowered(x, y, z)) {
        oop.virtual(BlockTNT, "onBlockDestroyedByPlayer", self, .{ world, x, y, z, 1 });
        _ = world.setBlockWithNotify(x, y, z, 0);
    }
}

/// java: BlockTNT.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockTNT, world: *World, x: i32, y: i32, z: i32, id: i32) void {
    if (id > 0 and oop.virtual(Block, "canProvidePower", Block.blocksList[@intCast(id)].?, .{}) and world.isBlockIndirectlyGettingPowered(x, y, z)) {
        oop.virtual(BlockTNT, "onBlockDestroyedByPlayer", self, .{ world, x, y, z, 1 });
        _ = world.setBlockWithNotify(x, y, z, 0);
    }
}

/// java: BlockTNT.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockTNT, _: *java.Random) i32 {
    return 0;
}

/// java: BlockTNT.onBlockDestroyedByExplosion(LWorld;III)V
pub fn onBlockDestroyedByExplosion(_: *BlockTNT, world: *World, x: i32, y: i32, z: i32) void {
    const entity = EntityTNTPrimed.initAt(
        world,
        @as(f32, @floatFromInt(x)) + 0.5,
        @as(f32, @floatFromInt(y)) + 0.5,
        @as(f32, @floatFromInt(z)) + 0.5,
    );
    entity.fuse = world.rand.nextIntBound(@divTrunc(entity.fuse, 4)) +% @divTrunc(entity.fuse, 8);
    _ = world.entityJoinedWorld(&entity.base);
}

/// java: BlockTNT.onBlockDestroyedByPlayer(LWorld;IIII)V
pub fn onBlockDestroyedByPlayer(self: *BlockTNT, world: *World, x: i32, y: i32, z: i32, meta: i32) void {
    if (!world.isMultiplayerWorld()) {
        if ((meta & 1) == 0) {
            self.base.dropBlockAsItem_do(world, x, y, z, ItemStack.init(Blocks.id.tnt, 1, 0));
        } else {
            const entity = EntityTNTPrimed.initAt(
                world,
                @as(f32, @floatFromInt(x)) + 0.5,
                @as(f32, @floatFromInt(y)) + 0.5,
                @as(f32, @floatFromInt(z)) + 0.5,
            );
            _ = world.entityJoinedWorld(&entity.base);
            world.playSoundAtEntity(&entity.base, "random.fuse", 1.0, 1.0);
        }
    }
}

/// java: BlockTNT.onBlockClicked(LWorld;IIILEntityPlayer;)V
pub fn onBlockClicked(self: *BlockTNT, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) void {
    if (player.getCurrentEquippedItem() != null and player.getCurrentEquippedItem().?.item_id == Items.id.flintAndSteel) {
        _ = world.setBlockMetadata(x, y, z, 1);
    }

    oop.super(BlockTNT, "onBlockClicked", self, .{ world, x, y, z, player });
}

/// java: BlockTNT.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(self: *BlockTNT, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) bool {
    return oop.super(BlockTNT, "blockActivated", self, .{ world, x, y, z, player });
}
