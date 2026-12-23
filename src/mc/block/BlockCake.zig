const java = @import("java");
const oop = java.oop;

const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockCake = @This();

pub const Base = Block;

base: Block,

/// java: BlockCake.<init>(II)V
pub fn init(self: *BlockCake, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.cakeMaterial);
    _ = self.base.setTickOnLoad(true);
}

/// java: BlockCake.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(self: *BlockCake, access: IBlockAccess, x: i32, y: i32, z: i32) void {
    const meta = access.getBlockMetadata(x, y, z);
    const inset: f32 = 1.0 / 16.0;
    const width: f32 = @as(f32, @floatFromInt(1 + meta *% 2)) / 16.0;
    const height: f32 = 0.5;
    self.base.setBlockBounds(width, 0.0, inset, 1.0 - inset, height, 1.0 - inset);
}

/// java: BlockCake.setBlockBoundsForItemRender()V
pub fn setBlockBoundsForItemRender(self: *BlockCake) void {
    const inset: f32 = 1.0 / 16.0;
    const height: f32 = 0.5;
    self.base.setBlockBounds(inset, 0.0, inset, 1.0 - inset, height, 1.0 - inset);
}

/// java: BlockCake.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockCake, world: *World, x: i32, y: i32, z: i32) ?*AxisAlignedBB {
    const meta = world.getBlockMetadata(x, y, z);
    const inset: f32 = 1.0 / 16.0;
    const width: f32 = @as(f32, @floatFromInt(1 + meta *% 2)) / 16.0;
    const height: f32 = 0.5;
    return AxisAlignedBB.getBoundingBoxFromPool(
        @as(f32, @floatFromInt(x)) + width,
        @floatFromInt(y),
        @as(f32, @floatFromInt(z)) + inset,
        @as(f32, @floatFromInt(x + 1)) - inset,
        @as(f32, @floatFromInt(y)) + height - inset,
        @as(f32, @floatFromInt(z + 1)) - inset,
    );
}

/// java: BlockCake.getSelectedBoundingBoxFromPool(LWorld;III)LAxisAlignedBB; (client only)
pub fn getSelectedBoundingBoxFromPool(_: *BlockCake, world: *World, x: i32, y: i32, z: i32) *AxisAlignedBB {
    const meta = world.getBlockMetadata(x, y, z);
    const inset: f32 = 1.0 / 16.0;
    const width: f32 = @as(f32, @floatFromInt(1 + meta *% 2)) / 16.0;
    const height: f32 = 0.5;
    return AxisAlignedBB.getBoundingBoxFromPool(
        @as(f32, @floatFromInt(x)) + width,
        @floatFromInt(y),
        @as(f32, @floatFromInt(z)) + inset,
        @as(f32, @floatFromInt(x + 1)) - inset,
        @as(f32, @floatFromInt(y)) + height,
        @as(f32, @floatFromInt(z + 1)) - inset,
    );
}

/// java: BlockCake.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockCake, face: i32, meta: i32) i32 {
    if (face == 1) return self.base.block_index_in_texture;
    if (face == 0) return self.base.block_index_in_texture + 3;
    if (meta > 0 and face == 4) return self.base.block_index_in_texture + 2;
    return self.base.block_index_in_texture + 1;
}

/// java: BlockCake.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockCake, face: i32) i32 {
    if (face == 1) return self.base.block_index_in_texture;
    if (face == 0) return self.base.block_index_in_texture + 3;
    return self.base.block_index_in_texture + 1;
}

/// java: BlockCake.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockCake) bool {
    return false;
}

/// java: BlockCake.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockCake) bool {
    return false;
}

/// java: BlockCake.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(self: *BlockCake, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) bool {
    self.eatCakeSlice(world, x, y, z, player);
    return true;
}

/// java: BlockCake.onBlockClicked(LWorld;IIILEntityPlayer;)V
pub fn onBlockClicked(self: *BlockCake, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) void {
    self.eatCakeSlice(world, x, y, z, player);
}

/// java: BlockCake.eatCakeSlice(LWorld;IIILEntityPlayer;)V
fn eatCakeSlice(_: *BlockCake, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) void {
    const living = oop.cast(EntityLiving, player);
    if (living.health < 20) {
        oop.virtual(EntityLiving, "heal", living, .{3});
        const new_meta = world.getBlockMetadata(x, y, z) + 1;
        if (new_meta >= 6) {
            _ = world.setBlockWithNotify(x, y, z, 0);
        } else {
            world.setBlockMetadataWithNotify(x, y, z, new_meta);
            world.markBlockNeedsUpdate(x, y, z);
        }
    }
}

/// java: BlockCake.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(self: *BlockCake, world: *World, x: i32, y: i32, z: i32) bool {
    return if (!oop.super(BlockCake, "canPlaceBlockAt", self, .{ world, x, y, z })) false else oop.virtual(BlockCake, "canBlockStay", self, .{ world, x, y, z });
}

/// java: BlockCake.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockCake, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    if (!oop.virtual(BlockCake, "canBlockStay", self, .{ world, x, y, z })) {
        self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
        _ = world.setBlockWithNotify(x, y, z, 0);
    }
}

/// java: BlockCake.canBlockStay(LWorld;III)Z
pub fn canBlockStay(_: *BlockCake, world: *World, x: i32, y: i32, z: i32) bool {
    return oop.virtual(Material, "isSolid", world.getBlockMaterial(x, y - 1, z), .{});
}

/// java: BlockCake.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockCake, _: *java.Random) i32 {
    return 0;
}

/// java: BlockCake.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockCake, _: i32, _: *java.Random) i32 {
    return 0;
}
