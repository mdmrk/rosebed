const java = @import("java");
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockCactus = @This();

pub const Base = Block;

base: Block,

/// java: BlockCactus.<init>(II)V
pub fn init(self: *BlockCactus, kind: Block.Kind, id: i32, texture: i32) void {
    self.base.initWithTexture(kind, id, texture, Material.cactus);
    _ = self.base.setTickOnLoad(true);
}

/// java: BlockCactus.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockCactus, world: *World, x: i32, y: i32, z: i32, _: *java.Random) void {
    if (world.isAirBlock(x, y + 1, z)) {
        var height: i32 = 1;
        while (world.getBlockId(x, y - height, z) == self.base.block_id) : (height += 1) {}

        if (height < 3) {
            const meta = world.getBlockMetadata(x, y, z);
            if (meta == 15) {
                _ = world.setBlockWithNotify(x, y + 1, z, self.base.block_id);
                world.setBlockMetadataWithNotify(x, y, z, 0);
            } else {
                world.setBlockMetadataWithNotify(x, y, z, meta + 1);
            }
        }
    }
}

/// java: BlockCactus.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockCactus, _: *World, x: i32, y: i32, z: i32) ?*AxisAlignedBB {
    const inset: f32 = 1.0 / 16.0;
    return AxisAlignedBB.getBoundingBoxFromPool(
        @as(f32, @floatFromInt(x)) + inset,
        @floatFromInt(y),
        @as(f32, @floatFromInt(z)) + inset,
        @as(f32, @floatFromInt(x + 1)) - inset,
        @as(f32, @floatFromInt(y + 1)) - inset,
        @as(f32, @floatFromInt(z + 1)) - inset,
    );
}

/// java: BlockCactus.getSelectedBoundingBoxFromPool(LWorld;III)LAxisAlignedBB; (client only)
pub fn getSelectedBoundingBoxFromPool(_: *BlockCactus, _: *World, x: i32, y: i32, z: i32) *AxisAlignedBB {
    const inset: f32 = 1.0 / 16.0;
    return AxisAlignedBB.getBoundingBoxFromPool(
        @as(f32, @floatFromInt(x)) + inset,
        @floatFromInt(y),
        @as(f32, @floatFromInt(z)) + inset,
        @as(f32, @floatFromInt(x + 1)) - inset,
        @floatFromInt(y + 1),
        @as(f32, @floatFromInt(z + 1)) - inset,
    );
}

/// java: BlockCactus.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockCactus, face: i32) i32 {
    return if (face == 1) self.base.block_index_in_texture - 1 else if (face == 0) self.base.block_index_in_texture + 1 else self.base.block_index_in_texture;
}

/// java: BlockCactus.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockCactus) bool {
    return false;
}

/// java: BlockCactus.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockCactus) bool {
    return false;
}

/// java: BlockCactus.getRenderType()I (client only)
pub fn getRenderType(_: *BlockCactus) i32 {
    return 13;
}

/// java: BlockCactus.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(self: *BlockCactus, world: *World, x: i32, y: i32, z: i32) bool {
    return if (!oop.super(BlockCactus, "canPlaceBlockAt", self, .{ world, x, y, z })) false else oop.virtual(BlockCactus, "canBlockStay", self, .{ world, x, y, z });
}

/// java: BlockCactus.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockCactus, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    if (!oop.virtual(BlockCactus, "canBlockStay", self, .{ world, x, y, z })) {
        self.base.dropBlockAsItem(world, x, y, z, world.getBlockMetadata(x, y, z));
        _ = world.setBlockWithNotify(x, y, z, 0);
    }
}

/// java: BlockCactus.canBlockStay(LWorld;III)Z
pub fn canBlockStay(_: *BlockCactus, world: *World, x: i32, y: i32, z: i32) bool {
    if (oop.virtual(Material, "isSolid", world.getBlockMaterial(x - 1, y, z), .{})) {
        return false;
    } else if (oop.virtual(Material, "isSolid", world.getBlockMaterial(x + 1, y, z), .{})) {
        return false;
    } else if (oop.virtual(Material, "isSolid", world.getBlockMaterial(x, y, z - 1), .{})) {
        return false;
    } else if (oop.virtual(Material, "isSolid", world.getBlockMaterial(x, y, z + 1), .{})) {
        return false;
    } else {
        const below = world.getBlockId(x, y - 1, z);
        return below == Blocks.id.cactus or below == Blocks.id.sand;
    }
}

/// java: BlockCactus.onEntityCollidedWithBlock(LWorld;IIILEntity;)V
pub fn onEntityCollidedWithBlock(_: *BlockCactus, _: *World, _: i32, _: i32, _: i32, entity: *Entity) void {
    _ = oop.virtual(Entity, "attackEntityFrom", entity, .{ null, 1 });
}
