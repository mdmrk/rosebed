const oop = @import("java").oop;

const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockFence = @This();

pub const Base = Block;

base: Block,

/// java: BlockFence.<init>(II)V
pub fn init(self: *BlockFence, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.wood);
}

/// java: BlockFence.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(self: *BlockFence, world: *World, x: i32, y: i32, z: i32) bool {
    if (world.getBlockId(x, y - 1, z) == self.base.block_id) return true;
    if (!oop.virtual(Material, "isSolid", world.getBlockMaterial(x, y - 1, z), .{})) return false;
    return oop.super(BlockFence, "canPlaceBlockAt", self, .{ world, x, y, z });
}

/// java: BlockFence.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockFence, _: *World, x: i32, y: i32, z: i32) ?*AxisAlignedBB {
    return AxisAlignedBB.getBoundingBoxFromPool(
        @as(f64, @floatFromInt(x)),
        @floatFromInt(y),
        @floatFromInt(z),
        @as(f64, @floatFromInt(x + 1)),
        @as(f64, @as(f32, @floatFromInt(y)) + 1.5),
        @as(f64, @floatFromInt(z + 1)),
    );
}

/// java: BlockFence.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockFence) bool {
    return false;
}

/// java: BlockFence.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockFence) bool {
    return false;
}

/// java: BlockFence.getRenderType()I
pub fn getRenderType(_: *BlockFence) i32 {
    return 11;
}
