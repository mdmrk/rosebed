const java = @import("java");

const Entity = @import("../entity/Entity.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Items = @import("../item/Items.zig");
const Material = @import("Material.zig");

const BlockWeb = @This();

pub const Base = Block;

base: Block,

/// java: BlockWeb.<init>(II)V
pub fn init(self: *BlockWeb, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.field_31068_A);
}

/// java: BlockWeb.onEntityCollidedWithBlock(LWorld;IIILEntity;)V
pub fn onEntityCollidedWithBlock(_: *BlockWeb, _: *World, _: i32, _: i32, _: i32, entity: *Entity) void {
    entity.is_in_web = true;
}

/// java: BlockWeb.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockWeb) bool {
    return false;
}

/// java: BlockWeb.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockWeb, _: *World, _: i32, _: i32, _: i32) ?*AxisAlignedBB {
    return null;
}

/// java: BlockWeb.getRenderType()I
pub fn getRenderType(_: *BlockWeb) i32 {
    return 1;
}

/// java: BlockWeb.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockWeb) bool {
    return false;
}

/// java: BlockWeb.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockWeb, _: i32, _: *java.Random) i32 {
    return Items.id.silk;
}
