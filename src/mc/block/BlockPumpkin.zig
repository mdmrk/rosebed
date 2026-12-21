const java = @import("java");
const oop = java.oop;

const EntityLiving = @import("../entity/EntityLiving.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");
const MathHelper = @import("../util/MathHelper.zig");

const BlockPumpkin = @This();

pub const Base = Block;

base: Block,
block_type: bool = false,

/// java: BlockPumpkin.<init>(IIZ)V
pub fn init(self: *BlockPumpkin, kind: Block.Kind, id: i32, texture: i32, block_type: bool) void {
    self.base.init(kind, id, Material.pumpkin);
    self.base.block_index_in_texture = texture;
    _ = self.base.setTickOnLoad(true);
    self.block_type = block_type;
}

/// java: BlockPumpkin.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *BlockPumpkin, face: i32, meta: i32) i32 {
    if (face == 1) {
        return self.base.block_index_in_texture;
    } else if (face == 0) {
        return self.base.block_index_in_texture;
    } else {
        var var3: i32 = self.base.block_index_in_texture + 1 + 16;
        if (self.block_type) {
            var3 += 1;
        }

        if (meta == 2 and face == 2) return var3;
        if (meta == 3 and face == 5) return var3;
        if (meta == 0 and face == 3) return var3;
        if (meta == 1 and face == 4) return var3;
        return self.base.block_index_in_texture + 16;
    }
}

/// java: BlockPumpkin.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockPumpkin, face: i32) i32 {
    if (face == 1) return self.base.block_index_in_texture;
    if (face == 0) return self.base.block_index_in_texture;
    if (face == 3) return self.base.block_index_in_texture + 1 + 16;
    return self.base.block_index_in_texture + 16;
}

/// java: BlockPumpkin.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockPumpkin, world: *World, x: i32, y: i32, z: i32) void {
    oop.super(BlockPumpkin, "onBlockAdded", self, .{ world, x, y, z });
}

/// java: BlockPumpkin.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(_: *BlockPumpkin, world: *World, x: i32, y: i32, z: i32) bool {
    const block_id = world.getBlockId(x, y, z);
    const is_ground = block_id == 0 or Block.blocksList[@intCast(block_id)].?.block_material.getIsGroundCover();
    return is_ground and world.isBlockNormalCube(x, y - 1, z);
}

/// java: BlockPumpkin.onBlockPlacedBy(LWorld;IIILEntityLiving;)V
pub fn onBlockPlacedBy(_: *BlockPumpkin, world: *World, x: i32, y: i32, z: i32, entity: *EntityLiving) void {
    const yaw: f32 = entity.base.rotation_yaw;
    const dir = MathHelper.floorDouble(@as(f64, yaw * 4.0 / 360.0) + 2.5) & 3;
    world.setBlockMetadataWithNotify(x, y, z, dir);
}
