const side = @import("mc_options").side;

const java = @import("java");
const oop = java.oop;

const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockStep = @This();

pub const Base = Block;

base: Block,
block_type: bool,

/// java: BlockStep.<clinit>()V
pub const step_types = [_][]const u8{ "stone", "sand", "wood", "cobble" };

/// java: BlockStep.<init>(IZ)V
pub fn init(self: *BlockStep, kind: Block.Kind, id: i32, block_type: bool) void {
    // Java's field is still false while the super constructor calls isOpaqueCube.
    self.block_type = false;
    self.base.initWithTexture(kind, id, 6, Material.rock);
    self.block_type = block_type;
    if (!block_type) {
        self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 0.5, 1.0);
    }

    _ = self.base.setLightOpacity(255);
}

/// java: BlockStep.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(_: *BlockStep, face: i32, meta: i32) i32 {
    return switch (meta) {
        0 => if (face <= 1) 6 else 5,
        1 => switch (face) {
            0 => 208,
            1 => 176,
            else => 192,
        },
        2 => 4,
        3 => 16,
        else => 6,
    };
}

/// java: BlockStep.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockStep, face: i32) i32 {
    return oop.virtual(Block, "getBlockTextureFromSideAndMetadata", &self.base, .{ face, 0 });
}

/// java: BlockStep.isOpaqueCube()Z
pub fn isOpaqueCube(self: *BlockStep) bool {
    return self.block_type;
}

/// java: BlockStep.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockStep, world: *World, x: i32, y: i32, z: i32) void {
    if (&self.base != Block.blocksList[Blocks.id.stairSingle]) {
        oop.super(BlockStep, "onBlockAdded", self, .{ world, x, y, z });
    }

    const below_id = world.getBlockId(x, y - 1, z);
    const meta = world.getBlockMetadata(x, y, z);
    const below_meta = world.getBlockMetadata(x, y - 1, z);
    if (meta == below_meta) {
        if (below_id == Blocks.id.stairSingle) {
            _ = world.setBlockWithNotify(x, y, z, 0);
            _ = world.setBlockAndMetadataWithNotify(x, y - 1, z, Blocks.id.stairDouble, meta);
        }
    }
}

/// java: BlockStep.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockStep, _: i32, _: *java.Random) i32 {
    return Blocks.id.stairSingle;
}

/// java: BlockStep.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(self: *BlockStep, _: *java.Random) i32 {
    return if (self.block_type) 2 else 1;
}

/// java: BlockStep.damageDropped(I)I
pub fn damageDropped(_: *BlockStep, meta: i32) i32 {
    return meta;
}

/// java: BlockStep.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(self: *BlockStep) bool {
    return self.block_type;
}

/// java: BlockStep.shouldSideBeRendered(LIBlockAccess;IIII)Z (client only)
pub fn shouldSideBeRendered(self: *BlockStep, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) bool {
    if (comptime side != .client) return oop.super(BlockStep, "shouldSideBeRendered", self, .{ access, x, y, z, face });
    if (&self.base != Block.blocksList[Blocks.id.stairSingle]) {
        _ = oop.super(BlockStep, "shouldSideBeRendered", self, .{ access, x, y, z, face });
    }

    return if (face == 1) true else if (!oop.super(BlockStep, "shouldSideBeRendered", self, .{ access, x, y, z, face })) false else if (face == 0) true else access.getBlockId(x, y, z) != self.base.block_id;
}
