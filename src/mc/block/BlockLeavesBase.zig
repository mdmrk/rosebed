const oop = @import("java").oop;

const IBlockAccess = @import("../world/IBlockAccess.zig");
const Block = @import("Block.zig");
const Material = @import("Material.zig");

const BlockLeavesBase = @This();

pub const Base = Block;

base: Block,
graphics_level: bool = false,

/// java: BlockLeavesBase.<init>(IILMaterial;Z)V
pub fn init(self: *BlockLeavesBase, kind: Block.Kind, id: i32, texture: i32, material: *Material, graphics_level: bool) void {
    self.base.initWithTexture(kind, id, texture, material);
    self.graphics_level = graphics_level;
}

/// java: BlockLeavesBase.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockLeavesBase) bool {
    return false;
}

/// java: BlockLeavesBase.shouldSideBeRendered(LIBlockAccess;IIII)Z
pub fn shouldSideBeRendered(self: *BlockLeavesBase, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) bool {
    const block_id = access.getBlockId(x, y, z);
    if (!self.graphics_level and block_id == self.base.block_id) return false;
    return oop.super(BlockLeavesBase, "shouldSideBeRendered", self, .{ access, x, y, z, face });
}
