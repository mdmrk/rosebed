const side = @import("mc_options").side;

const java = @import("java");
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const EntityItem = @import("../entity/EntityItem.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Items = @import("../item/Items.zig");
const ItemStack = @import("../item/ItemStack.zig");
const StatList = @import("../stats/StatList.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const EnumSkyBlock = @import("../util/EnumSkyBlock.zig").EnumSkyBlock;
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockSnow = @This();

pub const Base = Block;

base: Block,

/// java: BlockSnow.<init>(II)V
pub fn init(self: *BlockSnow, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.snow);
    self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 2.0 / 16.0, 1.0);
    _ = self.base.setTickOnLoad(true);
}

/// java: BlockSnow.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(self: *BlockSnow, world: *World, x: i32, y: i32, z: i32) ?*AxisAlignedBB {
    const layers = world.getBlockMetadata(x, y, z) & 7;
    return if (layers >= 3) AxisAlignedBB.getBoundingBoxFromPool(@as(f64, @floatFromInt(x)) + self.base.min_x, @as(f64, @floatFromInt(y)) + self.base.min_y, @as(f64, @floatFromInt(z)) + self.base.min_z, @as(f64, @floatFromInt(x)) + self.base.max_x, @as(f64, @as(f32, @floatFromInt(y)) + 0.5), @as(f64, @floatFromInt(z)) + self.base.max_z) else null;
}

/// java: BlockSnow.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockSnow) bool {
    return false;
}

// Server name: isACube.
/// java: BlockSnow.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockSnow) bool {
    return false;
}

/// java: BlockSnow.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(self: *BlockSnow, access: IBlockAccess, x: i32, y: i32, z: i32) void {
    const layers = access.getBlockMetadata(x, y, z) & 7;
    const height = @as(f32, @floatFromInt(2 * (1 + layers))) / 16.0;
    self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, height, 1.0);
}

/// java: BlockSnow.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(_: *BlockSnow, world: *World, x: i32, y: i32, z: i32) bool {
    const below_id = world.getBlockId(x, y - 1, z);
    return if (below_id != 0 and oop.virtual(Block, "isOpaqueCube", Block.blocksList[@intCast(below_id)].?, .{})) oop.virtual(Material, "getIsSolid", world.getBlockMaterial(x, y - 1, z), .{}) else false;
}

/// java: BlockSnow.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockSnow, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    _ = self.dropIfUnsupported(world, x, y, z);
}

// Server name: func_275_g.
/// java: BlockSnow.func_314_h(LWorld;III)Z
fn dropIfUnsupported(self: *BlockSnow, world: *World, x: i32, y: i32, z: i32) bool {
    if (!oop.virtual(Block, "canPlaceBlockAt", &self.base, .{ world, x, y, z })) {
        self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
        _ = world.setBlockWithNotify(x, y, z, 0);
        return false;
    } else {
        return true;
    }
}

/// java: BlockSnow.harvestBlock(LWorld;LEntityPlayer;IIII)V
pub fn harvestBlock(self: *BlockSnow, world: *World, player: *EntityPlayer, x: i32, y: i32, z: i32, _: i32) void {
    const snowball = Items.id.snowball;
    const spread: f32 = 0.7;
    const dx: f64 = @as(f64, world.rand.nextFloat() * spread) + @as(f64, @as(f32, 1.0) - spread) * 0.5;
    const dy: f64 = @as(f64, world.rand.nextFloat() * spread) + @as(f64, @as(f32, 1.0) - spread) * 0.5;
    const dz: f64 = @as(f64, world.rand.nextFloat() * spread) + @as(f64, @as(f32, 1.0) - spread) * 0.5;
    const item = EntityItem.create(world, @as(f64, @floatFromInt(x)) + dx, @as(f64, @floatFromInt(y)) + dy, @as(f64, @floatFromInt(z)) + dz, ItemStack.init(snowball, 1, 0));
    item.delay_before_can_pickup = 10;
    _ = world.entityJoinedWorld(oop.cast(Entity, item));
    _ = world.setBlockWithNotify(x, y, z, 0);
    oop.virtual(EntityPlayer, "addStat", player, .{ StatList.mineBlockStatArray[@intCast(self.base.block_id)], 1 });
}

/// java: BlockSnow.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockSnow, _: i32, _: *java.Random) i32 {
    return Items.id.snowball;
}

/// java: BlockSnow.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockSnow, _: *java.Random) i32 {
    return 0;
}

/// java: BlockSnow.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockSnow, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    if (world.getSavedLightValue(EnumSkyBlock.block, x, y, z) > 11) {
        self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
        _ = world.setBlockWithNotify(x, y, z, 0);
    }
}

/// java: BlockSnow.shouldSideBeRendered(LIBlockAccess;IIII)Z (client only)
pub fn shouldSideBeRendered(self: *BlockSnow, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) bool {
    if (comptime side != .client) return oop.super(BlockSnow, "shouldSideBeRendered", self, .{ access, x, y, z, face });
    return if (face == 1) true else oop.super(BlockSnow, "shouldSideBeRendered", self, .{ access, x, y, z, face });
}
