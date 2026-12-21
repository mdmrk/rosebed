const Entity = @import("../entity/Entity.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockSoulSand = @This();

pub const Base = Block;

base: Block,

/// java: BlockSoulSand.<init>(II)V
pub fn init(self: *BlockSoulSand, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.sand);
}

/// java: BlockSoulSand.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockSoulSand, _: *World, x: i32, y: i32, z: i32) ?*AxisAlignedBB {
    const inset: f32 = 2.0 / 16.0;
    return AxisAlignedBB.getBoundingBoxFromPool(
        @as(f64, @floatFromInt(x)),
        @floatFromInt(y),
        @floatFromInt(z),
        @as(f64, @floatFromInt(x + 1)),
        @as(f64, @as(f32, @floatFromInt(y + 1)) - inset),
        @as(f64, @floatFromInt(z + 1)),
    );
}

/// java: BlockSoulSand.onEntityCollidedWithBlock(LWorld;IIILEntity;)V
pub fn onEntityCollidedWithBlock(_: *BlockSoulSand, _: *World, _: i32, _: i32, _: i32, entity: *Entity) void {
    entity.motion_x *= 0.4;
    entity.motion_z *= 0.4;
}
