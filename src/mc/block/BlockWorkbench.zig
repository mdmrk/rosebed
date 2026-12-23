const oop = @import("java").oop;

const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const World = @import("../world/World.zig");

const BlockWorkbench = @This();

pub const Base = Block;

base: Block,

/// java: BlockWorkbench.<init>(I)V
pub fn init(self: *BlockWorkbench, kind: Block.Kind, id: i32) void {
    self.base.init(kind, id, Material.wood);
    self.base.block_index_in_texture = 59;
}

/// java: BlockWorkbench.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(_: *BlockWorkbench, world: *World, x: i32, y: i32, z: i32, player: *EntityPlayer) bool {
    if (world.isMultiplayerWorld()) {
        return true;
    } else {
        oop.virtual(EntityPlayer, "displayWorkbenchGUI", player, .{ x, y, z });
        return true;
    }
}

/// java: BlockWorkbench.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockWorkbench, face: i32) i32 {
    if (face == 1) return self.base.block_index_in_texture - 16;
    if (face == 0) {
        const planks = Block.blocksList[@intCast(Blocks.id.planks)].?;
        return planks.getBlockTextureFromSide(0);
    }
    if (face != 2 and face != 4) return self.base.block_index_in_texture;
    return self.base.block_index_in_texture + 1;
}
