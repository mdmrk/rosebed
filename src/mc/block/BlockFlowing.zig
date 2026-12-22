const java = @import("java");
const oop = java.oop;

const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const BlockFluid = @import("BlockFluid.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockFlowing = @This();

pub const Base = BlockFluid;

base: BlockFluid,
num_adjacent_sources: i32,
is_optimal_flow_direction: [4]bool,
flow_cost: [4]i32,

/// java: BlockFlowing.<init>(ILMaterial;)V
pub fn init(self: *BlockFlowing, kind: Block.Kind, id: i32, material: *Material) void {
    self.base.init(kind, id, material);
    self.num_adjacent_sources = 0;
    self.is_optimal_flow_direction = @splat(false);
    self.flow_cost = @splat(0);
}

/// java: BlockFlowing.func_30003_j(LWorld;III)V
fn setStationary(self: *BlockFlowing, world: *World, x: i32, y: i32, z: i32) void {
    const meta = world.getBlockMetadata(x, y, z);
    _ = world.setBlockAndMetadata(x, y, z, self.base.base.block_id +% 1, meta);
    world.markBlocksDirty(x, y, z, x, y, z);
    world.markBlockNeedsUpdate(x, y, z);
}

/// java: BlockFlowing.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockFlowing, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    var decay = self.base.getFlowDecay(world, x, y, z);
    var step: i32 = 1;
    if (self.base.base.block_material == Material.lava and !world.isHellWorld()) {
        step = 2;
    }

    var may_settle = true;
    if (decay > 0) {
        const none: i32 = -100;
        self.num_adjacent_sources = 0;
        var smallest = self.getSmallestFlowDecay(world, x -% 1, y, z, none);
        smallest = self.getSmallestFlowDecay(world, x +% 1, y, z, smallest);
        smallest = self.getSmallestFlowDecay(world, x, y, z -% 1, smallest);
        smallest = self.getSmallestFlowDecay(world, x, y, z +% 1, smallest);
        var new_decay = smallest +% step;
        if (new_decay >= 8 or smallest < 0) {
            new_decay = -1;
        }

        if (self.base.getFlowDecay(world, x, y +% 1, z) >= 0) {
            const above = self.base.getFlowDecay(world, x, y +% 1, z);
            if (above >= 8) {
                new_decay = above;
            } else {
                new_decay = above +% 8;
            }
        }

        if (self.num_adjacent_sources >= 2 and self.base.base.block_material == Material.water) {
            if (oop.virtual(Material, "isSolid", world.getBlockMaterial(x, y -% 1, z), .{})) {
                new_decay = 0;
            } else if (world.getBlockMaterial(x, y -% 1, z) == self.base.base.block_material and world.getBlockMetadata(x, y, z) == 0) {
                new_decay = 0;
            }
        }

        if (self.base.base.block_material == Material.lava and decay < 8 and new_decay < 8 and new_decay > decay and rand.nextIntBound(4) != 0) {
            new_decay = decay;
            may_settle = false;
        }

        if (new_decay != decay) {
            decay = new_decay;
            if (new_decay < 0) {
                _ = world.setBlockWithNotify(x, y, z, 0);
            } else {
                world.setBlockMetadataWithNotify(x, y, z, new_decay);
                world.scheduleBlockUpdate(x, y, z, self.base.base.block_id, self.base.tickRate());
                world.notifyBlocksOfNeighborChange(x, y, z, self.base.base.block_id);
            }
        } else if (may_settle) {
            self.setStationary(world, x, y, z);
        }
    } else {
        self.setStationary(world, x, y, z);
    }

    if (self.liquidCanDisplaceBlock(world, x, y -% 1, z)) {
        if (decay >= 8) {
            _ = world.setBlockAndMetadataWithNotify(x, y -% 1, z, self.base.base.block_id, decay);
        } else {
            _ = world.setBlockAndMetadataWithNotify(x, y -% 1, z, self.base.base.block_id, decay +% 8);
        }
    } else if (decay >= 0 and (decay == 0 or self.blockBlocksFlow(world, x, y -% 1, z))) {
        const directions = self.getOptimalFlowDirections(world, x, y, z);
        var spread = decay +% step;
        if (decay >= 8) {
            spread = 1;
        }

        if (spread >= 8) {
            return;
        }

        if (directions[0]) {
            self.flowIntoBlock(world, x -% 1, y, z, spread);
        }

        if (directions[1]) {
            self.flowIntoBlock(world, x +% 1, y, z, spread);
        }

        if (directions[2]) {
            self.flowIntoBlock(world, x, y, z -% 1, spread);
        }

        if (directions[3]) {
            self.flowIntoBlock(world, x, y, z +% 1, spread);
        }
    }
}

/// java: BlockFlowing.flowIntoBlock(LWorld;IIII)V
fn flowIntoBlock(self: *BlockFlowing, world: *World, x: i32, y: i32, z: i32, decay: i32) void {
    if (self.liquidCanDisplaceBlock(world, x, y, z)) {
        const id = world.getBlockId(x, y, z);
        if (id > 0) {
            if (self.base.base.block_material == Material.lava) {
                self.base.triggerLavaMixEffects(world, x, y, z);
            } else {
                oop.virtual(Block, "dropBlockAsItem", Block.blocksList[@intCast(id)].?, .{ world, x, y, z, world.getBlockMetadata(x, y, z) });
            }
        }

        _ = world.setBlockAndMetadataWithNotify(x, y, z, self.base.base.block_id, decay);
    }
}

/// java: BlockFlowing.calculateFlowCost(LWorld;IIIII)I
fn calculateFlowCost(self: *BlockFlowing, world: *World, x: i32, y: i32, z: i32, depth: i32, from: i32) i32 {
    var best: i32 = 1000;

    var direction: i32 = 0;
    while (direction < 4) : (direction += 1) {
        if ((direction != 0 or from != 1) and (direction != 1 or from != 0) and (direction != 2 or from != 3) and (direction != 3 or from != 2)) {
            var next_x = x;
            var next_z = z;
            if (direction == 0) {
                next_x = x -% 1;
            }

            if (direction == 1) {
                next_x +%= 1;
            }

            if (direction == 2) {
                next_z = z -% 1;
            }

            if (direction == 3) {
                next_z +%= 1;
            }

            if (!self.blockBlocksFlow(world, next_x, y, next_z) and (world.getBlockMaterial(next_x, y, next_z) != self.base.base.block_material or world.getBlockMetadata(next_x, y, next_z) != 0)) {
                if (!self.blockBlocksFlow(world, next_x, y -% 1, next_z)) {
                    return depth;
                }

                if (depth < 4) {
                    const cost = self.calculateFlowCost(world, next_x, y, next_z, depth +% 1, direction);
                    if (cost < best) {
                        best = cost;
                    }
                }
            }
        }
    }

    return best;
}

/// java: BlockFlowing.getOptimalFlowDirections(LWorld;III)[Z
fn getOptimalFlowDirections(self: *BlockFlowing, world: *World, x: i32, y: i32, z: i32) *[4]bool {
    for (0..4) |i| {
        self.flow_cost[i] = 1000;
        var next_x = x;
        var next_z = z;
        if (i == 0) {
            next_x = x -% 1;
        }

        if (i == 1) {
            next_x +%= 1;
        }

        if (i == 2) {
            next_z = z -% 1;
        }

        if (i == 3) {
            next_z +%= 1;
        }

        if (!self.blockBlocksFlow(world, next_x, y, next_z) and (world.getBlockMaterial(next_x, y, next_z) != self.base.base.block_material or world.getBlockMetadata(next_x, y, next_z) != 0)) {
            if (!self.blockBlocksFlow(world, next_x, y -% 1, next_z)) {
                self.flow_cost[i] = 0;
            } else {
                self.flow_cost[i] = self.calculateFlowCost(world, next_x, y, next_z, 1, @intCast(i));
            }
        }
    }

    var best = self.flow_cost[0];

    for (1..4) |i| {
        if (self.flow_cost[i] < best) {
            best = self.flow_cost[i];
        }
    }

    for (0..4) |i| {
        self.is_optimal_flow_direction[i] = self.flow_cost[i] == best;
    }

    return &self.is_optimal_flow_direction;
}

/// java: BlockFlowing.blockBlocksFlow(LWorld;III)Z
fn blockBlocksFlow(_: *BlockFlowing, world: *World, x: i32, y: i32, z: i32) bool {
    const id = world.getBlockId(x, y, z);
    if (id != Blocks.id.doorWood and id != Blocks.id.doorSteel and id != Blocks.id.signPost and id != Blocks.id.ladder and id != Blocks.id.reed) {
        if (id == 0) {
            return false;
        } else {
            const material = Block.blocksList[@intCast(id)].?.block_material;
            return oop.virtual(Material, "getIsSolid", material, .{});
        }
    } else {
        return true;
    }
}

/// java: BlockFlowing.getSmallestFlowDecay(LWorld;IIII)I
pub fn getSmallestFlowDecay(self: *BlockFlowing, world: *World, x: i32, y: i32, z: i32, smallest: i32) i32 {
    var decay = self.base.getFlowDecay(world, x, y, z);
    if (decay < 0) {
        return smallest;
    } else {
        if (decay == 0) {
            self.num_adjacent_sources +%= 1;
        }

        if (decay >= 8) {
            decay = 0;
        }

        return if (smallest >= 0 and decay >= smallest) smallest else decay;
    }
}

/// java: BlockFlowing.liquidCanDisplaceBlock(LWorld;III)Z
fn liquidCanDisplaceBlock(self: *BlockFlowing, world: *World, x: i32, y: i32, z: i32) bool {
    const material = world.getBlockMaterial(x, y, z);
    return if (material == self.base.base.block_material) false else (if (material == Material.lava) false else !self.blockBlocksFlow(world, x, y, z));
}

/// java: BlockFlowing.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockFlowing, world: *World, x: i32, y: i32, z: i32) void {
    oop.super(BlockFlowing, "onBlockAdded", self, .{ world, x, y, z });
    if (world.getBlockId(x, y, z) == self.base.base.block_id) {
        world.scheduleBlockUpdate(x, y, z, self.base.base.block_id, self.base.tickRate());
    }
}
