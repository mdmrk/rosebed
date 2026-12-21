const java = @import("java");
const oop = java.oop;

const Block = @import("Block.zig");
const BlockFluid = @import("BlockFluid.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");
const World = @import("../world/World.zig");

const BlockStationary = @This();

pub const Base = BlockFluid;

// TODO(port: World) World.editingBlocks has no field yet, so it is mirrored here.
pub var editing_blocks: bool = false;

base: BlockFluid,

/// java: BlockStationary.<init>(ILMaterial;)V
pub fn init(self: *BlockStationary, kind: Block.Kind, id: i32, material: *Material) void {
    self.base.init(kind, id, material);
    _ = self.base.base.setTickOnLoad(false);
    if (material == Material.lava) {
        _ = self.base.base.setTickOnLoad(true);
    }
}

/// java: BlockStationary.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockStationary, world: *World, x: i32, y: i32, z: i32, id: i32) void {
    _ = oop.super(BlockStationary, "onNeighborBlockChange", self, .{ world, x, y, z, id });
    if (world.getBlockId(x, y, z) == self.base.base.block_id) {
        self.func_30004_j(world, x, y, z);
    }
}

/// java: BlockStationary.func_30004_j(LWorld;III)V
fn func_30004_j(self: *BlockStationary, world: *World, x: i32, y: i32, z: i32) void {
    const meta = world.getBlockMetadata(x, y, z);
    editing_blocks = true;
    _ = world.setBlockAndMetadata(x, y, z, self.base.base.block_id - 1, meta);
    world.markBlocksDirty(x, y, z, x, y, z);
    world.scheduleBlockUpdate(x, y, z, self.base.base.block_id - 1, oop.super(BlockStationary, "tickRate", self, .{}));
    editing_blocks = false;
}

/// java: BlockStationary.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockStationary, world: *World, x_in: i32, y_in: i32, z_in: i32, rand: *java.Random) void {
    if (self.base.base.block_material == Material.lava) {
        var x = x_in;
        var y = y_in;
        var z = z_in;
        const count = rand.nextIntBound(3);
        var i: i32 = 0;
        while (i < count) : (i += 1) {
            x += rand.nextIntBound(3) - 1;
            y += 1;
            z += rand.nextIntBound(3) - 1;
            const block_id = world.getBlockId(x, y, z);
            if (block_id == 0) {
                if (self.func_301_k(world, x - 1, y, z) or self.func_301_k(world, x + 1, y, z) or self.func_301_k(world, x, y, z - 1) or self.func_301_k(world, x, y, z + 1) or self.func_301_k(world, x, y - 1, z) or self.func_301_k(world, x, y + 1, z)) {
                    _ = world.setBlockWithNotify(x, y, z, Blocks.id.fire);
                    return;
                }
            } else if (oop.virtual(Material, "getIsSolid", Block.blocksList[@intCast(block_id)].?.block_material, .{})) {
                return;
            }
        }
    }
}

/// java: BlockStationary.func_301_k(LWorld;III)Z
fn func_301_k(_: *BlockStationary, world: *World, x: i32, y: i32, z: i32) bool {
    return oop.virtual(Material, "getBurning", world.getBlockMaterial(x, y, z), .{});
}
