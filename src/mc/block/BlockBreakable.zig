const oop = @import("java").oop;

const Block = @import("Block.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const Material = @import("Material.zig");

const BlockBreakable = @This();

pub const Base = Block;

base: Block,
local_flag: bool = false,

/// java: BlockBreakable.<init>(IILMaterial;Z)V
pub fn init(self: *BlockBreakable, kind: Block.Kind, id: i32, texture: i32, material: *Material, local_flag: bool) void {
    self.base.initWithTexture(kind, id, texture, material);
    self.local_flag = local_flag;
}

/// java: BlockBreakable.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockBreakable) bool {
    return false;
}

/// java: BlockBreakable.shouldSideBeRendered(LIBlockAccess;IIII)Z
pub fn shouldSideBeRendered(self: *BlockBreakable, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) bool {
    const block_id = access.getBlockId(x, y, z);
    return if (!self.local_flag and block_id == self.base.block_id) false else oop.super(BlockBreakable, "shouldSideBeRendered", self, .{ access, x, y, z, face });
}
