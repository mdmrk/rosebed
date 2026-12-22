const java = @import("java");
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const Vec3D = @import("../util/Vec3D.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Block = @import("Block.zig");
const Blocks = @import("Blocks.zig");
const Material = @import("Material.zig");

const BlockFluid = @This();

pub const Base = Block;

base: Block,

/// java: BlockFluid.<init>(ILMaterial;)V
pub fn init(self: *BlockFluid, kind: Block.Kind, id: i32, material: *Material) void {
    const tex: i32 = if (material == Material.lava) 14 * 16 + 13 else 12 * 16 + 13;
    self.base.initWithTexture(kind, id, tex, material);
    self.base.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 1.0);
    _ = self.base.setTickOnLoad(true);
}

/// java: BlockFluid.colorMultiplier(LIBlockAccess;III)I
pub fn colorMultiplier(_: *BlockFluid, _: IBlockAccess, _: i32, _: i32, _: i32) i32 {
    return 16777215;
}

/// java: BlockFluid.getPercentAir(I)F
pub fn getPercentAir(meta_in: i32) f32 {
    var meta: i32 = meta_in;
    if (meta >= 8) {
        meta = 0;
    }
    const result: f32 = @as(f32, @floatFromInt(meta + 1)) / 9.0;
    return result;
}

/// java: BlockFluid.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *BlockFluid, face: i32) i32 {
    return if (face != 0 and face != 1) self.base.block_index_in_texture + 1 else self.base.block_index_in_texture;
}

/// java: BlockFluid.getFlowDecay(LWorld;III)I
pub fn getFlowDecay(self: *BlockFluid, world: *World, x: i32, y: i32, z: i32) i32 {
    return if (world.getBlockMaterial(x, y, z) != self.base.block_material) -1 else world.getBlockMetadata(x, y, z);
}

/// java: BlockFluid.getEffectiveFlowDecay(LIBlockAccess;III)I
pub fn getEffectiveFlowDecay(self: *BlockFluid, access: IBlockAccess, x: i32, y: i32, z: i32) i32 {
    if (access.getBlockMaterial(x, y, z) != self.base.block_material) {
        return -1;
    } else {
        var meta: i32 = access.getBlockMetadata(x, y, z);
        if (meta >= 8) {
            meta = 0;
        }
        return meta;
    }
}

/// java: BlockFluid.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *BlockFluid) bool {
    return false;
}

/// java: BlockFluid.isOpaqueCube()Z
pub fn isOpaqueCube(_: *BlockFluid) bool {
    return false;
}

/// java: BlockFluid.canCollideCheck(IZ)Z
pub fn canCollideCheck(_: *BlockFluid, face: i32, full_respawn: bool) bool {
    return full_respawn and face == 0;
}

/// java: BlockFluid.getIsBlockSolid(LIBlockAccess;IIII)Z
pub fn getIsBlockSolid(self: *BlockFluid, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) bool {
    const mat = access.getBlockMaterial(x, y, z);
    if (mat == self.base.block_material) return false;
    if (mat == Material.ice) return false;
    if (face == 1) return true;
    return oop.super(BlockFluid, "getIsBlockSolid", self, .{ access, x, y, z, face });
}

/// java: BlockFluid.shouldSideBeRendered(LIBlockAccess;IIII)Z
pub fn shouldSideBeRendered(self: *BlockFluid, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) bool {
    const mat = access.getBlockMaterial(x, y, z);
    if (mat == self.base.block_material) return false;
    if (mat == Material.ice) return false;
    if (face == 1) return true;
    return oop.super(BlockFluid, "shouldSideBeRendered", self, .{ access, x, y, z, face });
}

/// java: BlockFluid.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(_: *BlockFluid, _: *World, _: i32, _: i32, _: i32) ?*AxisAlignedBB {
    return null;
}

/// java: BlockFluid.getRenderType()I
pub fn getRenderType(_: *BlockFluid) i32 {
    return 4;
}

/// java: BlockFluid.idDropped(ILjava/util/Random;)I
pub fn idDropped(_: *BlockFluid, _: i32, _: *java.Random) i32 {
    return 0;
}

/// java: BlockFluid.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *BlockFluid, _: *java.Random) i32 {
    return 0;
}

/// java: BlockFluid.getFlowVector(LIBlockAccess;III)LVec3D;
pub fn getFlowVector(self: *BlockFluid, access: IBlockAccess, x: i32, y: i32, z: i32) Vec3D {
    var result: Vec3D = Vec3D.createVector(0.0, 0.0, 0.0);
    const center_decay: i32 = self.getEffectiveFlowDecay(access, x, y, z);

    for (0..4) |i| {
        const dir: i32 = @intCast(i);
        var nx: i32 = x;
        var nz: i32 = z;
        if (dir == 0) {
            nx = x - 1;
        }
        if (dir == 1) {
            nz = z - 1;
        }
        if (dir == 2) {
            nx += 1;
        }
        if (dir == 3) {
            nz += 1;
        }

        var neighbor_decay: i32 = self.getEffectiveFlowDecay(access, nx, y, nz);
        if (neighbor_decay < 0) {
            if (!oop.virtual(Material, "getIsSolid", access.getBlockMaterial(nx, y, nz), .{})) {
                neighbor_decay = self.getEffectiveFlowDecay(access, nx, y - 1, nz);
                if (neighbor_decay >= 0) {
                    const diff: i32 = neighbor_decay - (center_decay - 8);
                    result = result.addVector(
                        @as(f64, @floatFromInt((nx - x) * diff)),
                        @as(f64, @floatFromInt((y - y) * diff)),
                        @as(f64, @floatFromInt((nz - z) * diff)),
                    );
                }
            }
        } else if (neighbor_decay >= 0) {
            const diff: i32 = neighbor_decay - center_decay;
            result = result.addVector(
                @as(f64, @floatFromInt((nx - x) * diff)),
                @as(f64, @floatFromInt((y - y) * diff)),
                @as(f64, @floatFromInt((nz - z) * diff)),
            );
        }
    }

    if (access.getBlockMetadata(x, y, z) >= 8) {
        var enclosed: bool = false;
        if (enclosed or oop.virtual(BlockFluid, "getIsBlockSolid", self, .{ access, x, y, z - 1, 2 })) {
            enclosed = true;
        }
        if (enclosed or oop.virtual(BlockFluid, "getIsBlockSolid", self, .{ access, x, y, z + 1, 3 })) {
            enclosed = true;
        }
        if (enclosed or oop.virtual(BlockFluid, "getIsBlockSolid", self, .{ access, x - 1, y, z, 4 })) {
            enclosed = true;
        }
        if (enclosed or oop.virtual(BlockFluid, "getIsBlockSolid", self, .{ access, x + 1, y, z, 5 })) {
            enclosed = true;
        }
        if (enclosed or oop.virtual(BlockFluid, "getIsBlockSolid", self, .{ access, x, y + 1, z - 1, 2 })) {
            enclosed = true;
        }
        if (enclosed or oop.virtual(BlockFluid, "getIsBlockSolid", self, .{ access, x, y + 1, z + 1, 3 })) {
            enclosed = true;
        }
        if (enclosed or oop.virtual(BlockFluid, "getIsBlockSolid", self, .{ access, x - 1, y + 1, z, 4 })) {
            enclosed = true;
        }
        if (enclosed or oop.virtual(BlockFluid, "getIsBlockSolid", self, .{ access, x + 1, y + 1, z, 5 })) {
            enclosed = true;
        }
        if (enclosed) {
            result = result.normalize().addVector(0.0, -6.0, 0.0);
        }
    }

    result = result.normalize();
    return result;
}

// server variant of getFlowVector: java: BlockFluid.func_298_c(LIBlockAccess;III)LVec3D;
// the only difference is the enclosed test, which calls shouldSideBeRendered instead of getIsBlockSolid
pub fn getFlowVectorServer(self: *BlockFluid, access: IBlockAccess, x: i32, y: i32, z: i32) Vec3D {
    var result: Vec3D = Vec3D.createVector(0.0, 0.0, 0.0);
    const center_decay: i32 = self.getEffectiveFlowDecay(access, x, y, z);

    for (0..4) |i| {
        const dir: i32 = @intCast(i);
        var nx: i32 = x;
        var nz: i32 = z;
        if (dir == 0) {
            nx = x - 1;
        }
        if (dir == 1) {
            nz = z - 1;
        }
        if (dir == 2) {
            nx += 1;
        }
        if (dir == 3) {
            nz += 1;
        }

        var neighbor_decay: i32 = self.getEffectiveFlowDecay(access, nx, y, nz);
        if (neighbor_decay < 0) {
            if (!oop.virtual(Material, "getIsSolid", access.getBlockMaterial(nx, y, nz), .{})) {
                neighbor_decay = self.getEffectiveFlowDecay(access, nx, y - 1, nz);
                if (neighbor_decay >= 0) {
                    const diff: i32 = neighbor_decay - (center_decay - 8);
                    result = result.addVector(
                        @as(f64, @floatFromInt((nx - x) * diff)),
                        @as(f64, @floatFromInt((y - y) * diff)),
                        @as(f64, @floatFromInt((nz - z) * diff)),
                    );
                }
            }
        } else if (neighbor_decay >= 0) {
            const diff: i32 = neighbor_decay - center_decay;
            result = result.addVector(
                @as(f64, @floatFromInt((nx - x) * diff)),
                @as(f64, @floatFromInt((y - y) * diff)),
                @as(f64, @floatFromInt((nz - z) * diff)),
            );
        }
    }

    if (access.getBlockMetadata(x, y, z) >= 8) {
        var enclosed: bool = false;
        if (enclosed or oop.virtual(BlockFluid, "shouldSideBeRendered", self, .{ access, x, y, z - 1, 2 })) {
            enclosed = true;
        }
        if (enclosed or oop.virtual(BlockFluid, "shouldSideBeRendered", self, .{ access, x, y, z + 1, 3 })) {
            enclosed = true;
        }
        if (enclosed or oop.virtual(BlockFluid, "shouldSideBeRendered", self, .{ access, x - 1, y, z, 4 })) {
            enclosed = true;
        }
        if (enclosed or oop.virtual(BlockFluid, "shouldSideBeRendered", self, .{ access, x + 1, y, z, 5 })) {
            enclosed = true;
        }
        if (enclosed or oop.virtual(BlockFluid, "shouldSideBeRendered", self, .{ access, x, y + 1, z - 1, 2 })) {
            enclosed = true;
        }
        if (enclosed or oop.virtual(BlockFluid, "shouldSideBeRendered", self, .{ access, x, y + 1, z + 1, 3 })) {
            enclosed = true;
        }
        if (enclosed or oop.virtual(BlockFluid, "shouldSideBeRendered", self, .{ access, x - 1, y + 1, z, 4 })) {
            enclosed = true;
        }
        if (enclosed or oop.virtual(BlockFluid, "shouldSideBeRendered", self, .{ access, x + 1, y + 1, z, 5 })) {
            enclosed = true;
        }
        if (enclosed) {
            result = result.normalize().addVector(0.0, -6.0, 0.0);
        }
    }

    result = result.normalize();
    return result;
}

/// java: BlockFluid.velocityToAddToEntity(LWorld;IIILEntity;LVec3D;)V
pub fn velocityToAddToEntity(self: *BlockFluid, world: *World, x: i32, y: i32, z: i32, _: *Entity, velocity: *Vec3D) void {
    const flow = self.getFlowVector(world.blockAccess(), x, y, z);
    velocity.x_coord += flow.x_coord;
    velocity.y_coord += flow.y_coord;
    velocity.z_coord += flow.z_coord;
}

/// java: BlockFluid.tickRate()I
pub fn tickRate(self: *BlockFluid) i32 {
    if (self.base.block_material == Material.water) return 5;
    if (self.base.block_material == Material.lava) return 30;
    return 0;
}

/// java: BlockFluid.getBlockBrightness(LIBlockAccess;III)F
pub fn getBlockBrightness(_: *BlockFluid, access: IBlockAccess, x: i32, y: i32, z: i32) f32 {
    const below: f32 = access.getLightBrightness(x, y, z);
    const above: f32 = access.getLightBrightness(x, y + 1, z);
    return if (below > above) below else above;
}

/// java: BlockFluid.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(self: *BlockFluid, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    oop.super(BlockFluid, "updateTick", self, .{ world, x, y, z, rand });
}

/// java: BlockFluid.getRenderBlockPass()I
pub fn getRenderBlockPass(self: *BlockFluid) i32 {
    return if (self.base.block_material == Material.water) 1 else 0;
}

/// java: BlockFluid.randomDisplayTick(LWorld;IIILjava/util/Random;)V
pub fn randomDisplayTick(self: *BlockFluid, world: *World, x: i32, y: i32, z: i32, rand: *java.Random) void {
    if (self.base.block_material == Material.water and rand.nextIntBound(64) == 0) {
        const meta: i32 = world.getBlockMetadata(x, y, z);
        if (meta > 0 and meta < 8) {
            world.playSoundEffect(
                @as(f64, @as(f32, @floatFromInt(x)) + 0.5),
                @as(f64, @as(f32, @floatFromInt(y)) + 0.5),
                @as(f64, @as(f32, @floatFromInt(z)) + 0.5),
                "liquid.water",
                rand.nextFloat() * @as(f32, 0.25) + @as(f32, 12.0) / @as(f32, 16.0),
                rand.nextFloat() * @as(f32, 1.0) + @as(f32, 0.5),
            );
        }
    }

    if (self.base.block_material == Material.lava and
        world.getBlockMaterial(x, y + 1, z) == Material.air and
        !world.isBlockOpaqueCube(x, y + 1, z) and
        rand.nextIntBound(100) == 0)
    {
        const px: f64 = @as(f64, @as(f32, @floatFromInt(x)) + rand.nextFloat());
        const py: f64 = @as(f64, @floatFromInt(y)) + self.base.max_y;
        const pz: f64 = @as(f64, @as(f32, @floatFromInt(z)) + rand.nextFloat());
        world.spawnParticle("lava", px, py, pz, 0.0, 0.0, 0.0);
    }
}

/// java: BlockFluid.func_293_a(LIBlockAccess;IIILMaterial;)D
pub fn func_293_a(access: IBlockAccess, x: i32, y: i32, z: i32, material: *Material) f64 {
    var flow: Vec3D = undefined;
    if (material == Material.water) {
        const block = Block.blocksList[Blocks.id.waterMoving].?;
        flow = oop.cast(BlockFluid, block).getFlowVector(access, x, y, z);
    }
    if (material == Material.lava) {
        const block = Block.blocksList[Blocks.id.lavaMoving].?;
        flow = oop.cast(BlockFluid, block).getFlowVector(access, x, y, z);
    }
    return if (flow.x_coord == 0.0 and flow.z_coord == 0.0)
        -1000.0
    else
        java.Math.atan2(flow.z_coord, flow.x_coord) - java.Math.PI * 0.5;
}

/// java: BlockFluid.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(self: *BlockFluid, world: *World, x: i32, y: i32, z: i32) void {
    self.checkForHarden(world, x, y, z);
}

/// java: BlockFluid.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(self: *BlockFluid, world: *World, x: i32, y: i32, z: i32, _: i32) void {
    self.checkForHarden(world, x, y, z);
}

/// java: BlockFluid.checkForHarden(LWorld;III)V
fn checkForHarden(self: *BlockFluid, world: *World, x: i32, y: i32, z: i32) void {
    if (world.getBlockId(x, y, z) == self.base.block_id) {
        if (self.base.block_material == Material.lava) {
            var near_water: bool = false;
            if (near_water or world.getBlockMaterial(x, y, z - 1) == Material.water) {
                near_water = true;
            }
            if (near_water or world.getBlockMaterial(x, y, z + 1) == Material.water) {
                near_water = true;
            }
            if (near_water or world.getBlockMaterial(x - 1, y, z) == Material.water) {
                near_water = true;
            }
            if (near_water or world.getBlockMaterial(x + 1, y, z) == Material.water) {
                near_water = true;
            }
            if (near_water or world.getBlockMaterial(x, y + 1, z) == Material.water) {
                near_water = true;
            }
            if (near_water) {
                const meta: i32 = world.getBlockMetadata(x, y, z);
                if (meta == 0) {
                    _ = world.setBlockWithNotify(x, y, z, Blocks.id.obsidian);
                } else if (meta <= 4) {
                    _ = world.setBlockWithNotify(x, y, z, Blocks.id.cobblestone);
                }
                self.triggerLavaMixEffects(world, x, y, z);
            }
        }
    }
}

/// java: BlockFluid.triggerLavaMixEffects(LWorld;III)V
pub fn triggerLavaMixEffects(self: *BlockFluid, world: *World, x: i32, y: i32, z: i32) void {
    _ = self;
    world.playSoundEffect(
        @as(f64, @as(f32, @floatFromInt(x)) + 0.5),
        @as(f64, @as(f32, @floatFromInt(y)) + 0.5),
        @as(f64, @as(f32, @floatFromInt(z)) + 0.5),
        "random.fizz",
        0.5,
        @as(f32, 2.6) + (world.rand.nextFloat() - world.rand.nextFloat()) * @as(f32, 0.8),
    );

    for (0..8) |_| {
        world.spawnParticle(
            "largesmoke",
            @as(f64, @floatFromInt(x)) + java.Math.random(),
            @as(f64, @floatFromInt(y)) + 1.2,
            @as(f64, @floatFromInt(z)) + java.Math.random(),
            0.0,
            0.0,
            0.0,
        );
    }
}
