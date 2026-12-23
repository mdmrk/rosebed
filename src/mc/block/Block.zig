const std = @import("std");

const java = @import("java");
const oop = java.oop;
const side = @import("mc_options").side;

const Entity = @import("../entity/Entity.zig");
const EntityItem = @import("../entity/EntityItem.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const ItemStack = @import("../item/ItemStack.zig");
const StatCollector = @import("../misc/StatCollector.zig");
const StatList = @import("../stats/StatList.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const MovingObjectPosition = @import("../util/MovingObjectPosition.zig");
const Vec3D = @import("../util/Vec3D.zig");
const IBlockAccess = @import("../world/IBlockAccess.zig");
const World = @import("../world/World.zig");
const Material = @import("Material.zig");
const StepSound = @import("StepSound.zig");
const StepSoundSand = @import("StepSoundSand.zig");
const StepSoundStone = @import("StepSoundStone.zig");

const Block = @This();

const client = side == .client;

// TODO(port: blocks-*): one tag per class Block.<clinit> instantiates (Blocks.zig), named after it.
pub const Kind = enum {
    plain,
    BlockNote,
    BlockMobSpawner,
    BlockFurnace,
    BlockDispenser,
    BlockSign,
    BlockPistonBase,
    BlockPistonExtension,
    BlockSapling,
    BlockTallGrass,
    BlockGrass,
    BlockPortal,
    BlockFire,
    BlockPressurePlate,
    BlockStationary,
    BlockDoor,
    BlockTrapDoor,
    BlockRedstoneOre,
    BlockLever,
    BlockButton,
    BlockLadder,
    BlockFarmland,
    BlockIce,
    BlockCake,
    BlockReed,
    BlockLockedChest,
    BlockPumpkin,
    BlockLog,
    BlockSponge,
    BlockMushroom,
    BlockWorkbench,
    BlockDeadBush,
    BlockFlower,
    BlockObsidian,
    BlockGlass,
    BlockWeb,
    BlockSoulSand,
    BlockFence,
    BlockCloth,
    BlockSnowBlock,
    BlockOre,
    BlockClay,
    BlockGlowStone,
    BlockOreStorage,
    BlockStone,
    BlockSandStone,
    BlockSand,
    BlockGravel,
    BlockDirt,
    BlockNetherrack,
    BlockBookshelf,
    BlockCactus,
    BlockStep,
    BlockSnow,
    BlockTorch,
    BlockStairs,
    BlockCrops,
    BlockFlowing,
    BlockRedstoneTorch,
    BlockRedstoneRepeater,
    BlockRedstoneWire,
    BlockTNT,
    BlockLeaves,
    BlockBed,
    BlockRail,
    BlockDetectorRail,
    BlockChest,
    BlockJukeBox,
    BlockPistonMoving,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => Block,
            .BlockNote => @import("BlockNote.zig"),
            .BlockMobSpawner => @import("BlockMobSpawner.zig"),
            .BlockFurnace => @import("BlockFurnace.zig"),
            .BlockDispenser => @import("BlockDispenser.zig"),
            .BlockSign => @import("BlockSign.zig"),
            .BlockPistonBase => @import("BlockPistonBase.zig"),
            .BlockPistonExtension => @import("BlockPistonExtension.zig"),
            .BlockSapling => @import("BlockSapling.zig"),
            .BlockTallGrass => @import("BlockTallGrass.zig"),
            .BlockGrass => @import("BlockGrass.zig"),
            .BlockPortal => @import("BlockPortal.zig"),
            .BlockFire => @import("BlockFire.zig"),
            .BlockPressurePlate => @import("BlockPressurePlate.zig"),
            .BlockStationary => @import("BlockStationary.zig"),
            .BlockDoor => @import("BlockDoor.zig"),
            .BlockTrapDoor => @import("BlockTrapDoor.zig"),
            .BlockRedstoneOre => @import("BlockRedstoneOre.zig"),
            .BlockLever => @import("BlockLever.zig"),
            .BlockButton => @import("BlockButton.zig"),
            .BlockLadder => @import("BlockLadder.zig"),
            .BlockFarmland => @import("BlockFarmland.zig"),
            .BlockIce => @import("BlockIce.zig"),
            .BlockCake => @import("BlockCake.zig"),
            .BlockReed => @import("BlockReed.zig"),
            .BlockLockedChest => @import("BlockLockedChest.zig"),
            .BlockPumpkin => @import("BlockPumpkin.zig"),
            .BlockLog => @import("BlockLog.zig"),
            .BlockSponge => @import("BlockSponge.zig"),
            .BlockMushroom => @import("BlockMushroom.zig"),
            .BlockWorkbench => @import("BlockWorkbench.zig"),
            .BlockDeadBush => @import("BlockDeadBush.zig"),
            .BlockFlower => @import("BlockFlower.zig"),
            .BlockObsidian => @import("BlockObsidian.zig"),
            .BlockGlass => @import("BlockGlass.zig"),
            .BlockWeb => @import("BlockWeb.zig"),
            .BlockSoulSand => @import("BlockSoulSand.zig"),
            .BlockFence => @import("BlockFence.zig"),
            .BlockCloth => @import("BlockCloth.zig"),
            .BlockSnowBlock => @import("BlockSnowBlock.zig"),
            .BlockOre => @import("BlockOre.zig"),
            .BlockClay => @import("BlockClay.zig"),
            .BlockGlowStone => @import("BlockGlowStone.zig"),
            .BlockOreStorage => @import("BlockOreStorage.zig"),
            .BlockStone => @import("BlockStone.zig"),
            .BlockSandStone => @import("BlockSandStone.zig"),
            .BlockSand => @import("BlockSand.zig"),
            .BlockGravel => @import("BlockGravel.zig"),
            .BlockDirt => @import("BlockDirt.zig"),
            .BlockNetherrack => @import("BlockNetherrack.zig"),
            .BlockBookshelf => @import("BlockBookshelf.zig"),
            .BlockCactus => @import("BlockCactus.zig"),
            .BlockStep => @import("BlockStep.zig"),
            .BlockSnow => @import("BlockSnow.zig"),
            .BlockTorch => @import("BlockTorch.zig"),
            .BlockStairs => @import("BlockStairs.zig"),
            .BlockCrops => @import("BlockCrops.zig"),
            .BlockFlowing => @import("BlockFlowing.zig"),
            .BlockRedstoneTorch => @import("BlockRedstoneTorch.zig"),
            .BlockRedstoneRepeater => @import("BlockRedstoneRepeater.zig"),
            .BlockRedstoneWire => @import("BlockRedstoneWire.zig"),
            .BlockTNT => @import("BlockTNT.zig"),
            .BlockLeaves => @import("BlockLeaves.zig"),
            .BlockBed => @import("BlockBed.zig"),
            .BlockRail => @import("BlockRail.zig"),
            .BlockDetectorRail => @import("BlockDetectorRail.zig"),
            .BlockChest => @import("BlockChest.zig"),
            .BlockJukeBox => @import("BlockJukeBox.zig"),
            .BlockPistonMoving => @import("BlockPistonMoving.zig"),
        };
    }
};

pub const name_buf_len = 96;

// These sound statics are the first part of Block.<clinit>; the block instances follow it (blocked).
pub const soundPowderFootstep: *StepSound = &powder_storage;
pub const soundWoodFootstep: *StepSound = &wood_storage;
pub const soundGravelFootstep: *StepSound = &gravel_storage;
pub const soundGrassFootstep: *StepSound = &grass_storage;
pub const soundStoneFootstep: *StepSound = &stone_storage;
pub const soundMetalFootstep: *StepSound = &metal_storage;
pub const soundGlassFootstep: *StepSound = &glass_storage.base;
pub const soundClothFootstep: *StepSound = &cloth_storage;
pub const soundSandFootstep: *StepSound = &sand_storage.base;

var powder_storage: StepSound = .init(.plain, "stone", 1.0, 1.0);
var wood_storage: StepSound = .init(.plain, "wood", 1.0, 1.0);
var gravel_storage: StepSound = .init(.plain, "gravel", 1.0, 1.0);
var grass_storage: StepSound = .init(.plain, "grass", 1.0, 1.0);
var stone_storage: StepSound = .init(.plain, "stone", 1.0, 1.0);
var metal_storage: StepSound = .init(.plain, "stone", 1.0, 1.5);
var glass_storage: StepSoundStone = .init("stone", 1.0, 1.0);
var cloth_storage: StepSound = .init(.plain, "cloth", 1.0, 1.0);
var sand_storage: StepSoundSand = .init("sand", 1.0, 1.0);

pub var blocksList: [256]?*Block = @splat(null);
pub var tickOnLoad: [256]bool = @splat(false);
pub var opaqueCubeLookup: [256]bool = @splat(false);
pub var isBlockContainer: [256]bool = @splat(false);
pub var lightOpacity: [256]i32 = @splat(0);
pub var canBlockGrass: [256]bool = @splat(false);
pub var lightValue: [256]i32 = @splat(0);
// client name field_28032_t, server name requiresSelfNotify
pub var requiresSelfNotify: [256]bool = @splat(false);

kind: Kind,
block_index_in_texture: i32 = 0,
block_id: i32 = 0,
block_hardness: f32 = 0,
block_resistance: f32 = 0,
block_constructor_called: bool = false,
enable_stats: bool = false,
min_x: f64 = 0,
min_y: f64 = 0,
min_z: f64 = 0,
max_x: f64 = 0,
max_y: f64 = 0,
max_z: f64 = 0,
step_sound: *StepSound = undefined,
block_particle_gravity: f32 = 0,
block_material: *Material = undefined,
slipperiness: f32 = 0,
block_name: ?[]const u8 = null,

// Blocks have identity (blocksList holds them), so the constructor initialises storage the caller pinned.
/// java: Block.<init>(ILMaterial;)V
pub fn init(self: *Block, kind: Kind, id: i32, material: *Material) void {
    self.* = .{ .kind = kind };
    self.block_constructor_called = true;
    self.enable_stats = true;
    self.step_sound = soundPowderFootstep;
    self.block_particle_gravity = 1.0;
    self.slipperiness = 0.6;
    if (blocksList[@intCast(id)] != null) {
        std.debug.panic("Slot {d} is already occupied when adding a block", .{id});
    } else {
        self.block_material = material;
        blocksList[@intCast(id)] = self;
        self.block_id = id;
        self.setBlockBounds(0.0, 0.0, 0.0, 1.0, 1.0, 1.0);
        opaqueCubeLookup[@intCast(id)] = oop.virtual(Block, "isOpaqueCube", self, .{});
        lightOpacity[@intCast(id)] = if (oop.virtual(Block, "isOpaqueCube", self, .{})) 255 else 0;
        canBlockGrass[@intCast(id)] = !oop.virtual(Material, "getCanBlockGrass", material, .{});
        isBlockContainer[@intCast(id)] = false;
    }
}

/// java: Block.<init>(IILMaterial;)V
pub fn initWithTexture(self: *Block, kind: Kind, id: i32, texture: i32, material: *Material) void {
    self.init(kind, id, material);
    self.block_index_in_texture = texture;
}

// Server name: setRequiresSelfNotify.
/// java: Block.disableNeighborNotifyOnMetadataChange()LBlock;
pub fn disableNeighborNotifyOnMetadataChange(self: *Block) *Block {
    requiresSelfNotify[@intCast(self.block_id)] = true;
    return self;
}

// Server name: setFireBurnRates.
/// java: Block.initializeBlock()V
pub fn initializeBlock(_: *Block) void {}

/// java: Block.setStepSound(LStepSound;)LBlock;
pub fn setStepSound(self: *Block, sound: *StepSound) *Block {
    self.step_sound = sound;
    return self;
}

/// java: Block.setLightOpacity(I)LBlock;
pub fn setLightOpacity(self: *Block, opacity: i32) *Block {
    lightOpacity[@intCast(self.block_id)] = opacity;
    return self;
}

/// java: Block.setLightValue(F)LBlock;
pub fn setLightValue(self: *Block, value: f32) *Block {
    lightValue[@intCast(self.block_id)] = java.int.f2i(15.0 * value);
    return self;
}

/// java: Block.setResistance(F)LBlock;
pub fn setResistance(self: *Block, resistance: f32) *Block {
    self.block_resistance = resistance * 3.0;
    return self;
}

// Server name: isACube.
/// java: Block.renderAsNormalBlock()Z
pub fn renderAsNormalBlock(_: *Block) bool {
    return true;
}

/// java: Block.getRenderType()I (client only)
pub fn getRenderType(_: *Block) i32 {
    return 0;
}

/// java: Block.setHardness(F)LBlock;
pub fn setHardness(self: *Block, hardness: f32) *Block {
    self.block_hardness = hardness;
    if (self.block_resistance < hardness * 5.0) {
        self.block_resistance = hardness * 5.0;
    }

    return self;
}

/// java: Block.setBlockUnbreakable()LBlock;
pub fn setBlockUnbreakable(self: *Block) *Block {
    _ = self.setHardness(-1.0);
    return self;
}

/// java: Block.getHardness()F
pub fn getHardness(self: *Block) f32 {
    return self.block_hardness;
}

/// java: Block.setTickOnLoad(Z)LBlock;
pub fn setTickOnLoad(self: *Block, tick: bool) *Block {
    tickOnLoad[@intCast(self.block_id)] = tick;
    return self;
}

/// java: Block.setBlockBounds(FFFFFF)V
pub fn setBlockBounds(self: *Block, x0: f32, y0: f32, z0: f32, x1: f32, y1: f32, z1: f32) void {
    self.min_x = x0;
    self.min_y = y0;
    self.min_z = z0;
    self.max_x = x1;
    self.max_y = y1;
    self.max_z = z1;
}

/// java: Block.getBlockBrightness(LIBlockAccess;III)F (client only)
pub fn getBlockBrightness(self: *Block, access: IBlockAccess, x: i32, y: i32, z: i32) f32 {
    return access.getBrightness(x, y, z, lightValue[@intCast(self.block_id)]);
}

/// java: Block.shouldSideBeRendered(LIBlockAccess;IIII)Z
pub fn shouldSideBeRendered(self: *Block, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) bool {
    if (comptime !client) return oop.virtual(Material, "isSolid", access.getBlockMaterial(x, y, z), .{});
    return if (face == 0 and self.min_y > 0.0) true else if (face == 1 and self.max_y < 1.0) true else if (face == 2 and self.min_z > 0.0) true else if (face == 3 and self.max_z < 1.0) true else if (face == 4 and self.min_x > 0.0) true else if (face == 5 and self.max_x < 1.0) true else !access.isBlockOpaqueCube(x, y, z);
}

/// java: Block.getIsBlockSolid(LIBlockAccess;IIII)Z (client only)
pub fn getIsBlockSolid(_: *Block, access: IBlockAccess, x: i32, y: i32, z: i32, _: i32) bool {
    return oop.virtual(Material, "isSolid", access.getBlockMaterial(x, y, z), .{});
}

/// java: Block.getBlockTexture(LIBlockAccess;IIII)I (client only)
pub fn getBlockTexture(self: *Block, access: IBlockAccess, x: i32, y: i32, z: i32, face: i32) i32 {
    return oop.virtual(Block, "getBlockTextureFromSideAndMetadata", self, .{ face, access.getBlockMetadata(x, y, z) });
}

/// java: Block.getBlockTextureFromSideAndMetadata(II)I
pub fn getBlockTextureFromSideAndMetadata(self: *Block, face: i32, _: i32) i32 {
    return oop.virtual(Block, "getBlockTextureFromSide", self, .{face});
}

/// java: Block.getBlockTextureFromSide(I)I
pub fn getBlockTextureFromSide(self: *Block, _: i32) i32 {
    return self.block_index_in_texture;
}

/// java: Block.getSelectedBoundingBoxFromPool(LWorld;III)LAxisAlignedBB; (client only)
pub fn getSelectedBoundingBoxFromPool(self: *Block, _: *World, x: i32, y: i32, z: i32) *AxisAlignedBB {
    return AxisAlignedBB.getBoundingBoxFromPool(@as(f64, @floatFromInt(x)) + self.min_x, @as(f64, @floatFromInt(y)) + self.min_y, @as(f64, @floatFromInt(z)) + self.min_z, @as(f64, @floatFromInt(x)) + self.max_x, @as(f64, @floatFromInt(y)) + self.max_y, @as(f64, @floatFromInt(z)) + self.max_z);
}

// The ArrayList is an explicit list plus the allocator its add() would use.
/// java: Block.getCollidingBoundingBoxes(LWorld;IIILAxisAlignedBB;Ljava/util/ArrayList;)V
pub fn getCollidingBoundingBoxes(self: *Block, gpa: std.mem.Allocator, world: *World, x: i32, y: i32, z: i32, mask: *AxisAlignedBB, list: *std.ArrayList(*AxisAlignedBB)) void {
    const box = oop.virtual(Block, "getCollisionBoundingBoxFromPool", self, .{ world, x, y, z });
    if (box != null and mask.intersectsWith(box.?)) {
        list.append(gpa, box.?) catch @panic("OOM");
    }
}

/// java: Block.getCollisionBoundingBoxFromPool(LWorld;III)LAxisAlignedBB;
pub fn getCollisionBoundingBoxFromPool(self: *Block, _: *World, x: i32, y: i32, z: i32) ?*AxisAlignedBB {
    return AxisAlignedBB.getBoundingBoxFromPool(@as(f64, @floatFromInt(x)) + self.min_x, @as(f64, @floatFromInt(y)) + self.min_y, @as(f64, @floatFromInt(z)) + self.min_z, @as(f64, @floatFromInt(x)) + self.max_x, @as(f64, @floatFromInt(y)) + self.max_y, @as(f64, @floatFromInt(z)) + self.max_z);
}

/// java: Block.isOpaqueCube()Z
pub fn isOpaqueCube(_: *Block) bool {
    return true;
}

/// java: Block.canCollideCheck(IZ)Z
pub fn canCollideCheck(self: *Block, _: i32, _: bool) bool {
    return oop.virtual(Block, "isCollidable", self, .{});
}

/// java: Block.isCollidable()Z
pub fn isCollidable(_: *Block) bool {
    return true;
}

/// java: Block.updateTick(LWorld;IIILjava/util/Random;)V
pub fn updateTick(_: *Block, _: *World, _: i32, _: i32, _: i32, _: *java.Random) void {}

/// java: Block.randomDisplayTick(LWorld;IIILjava/util/Random;)V (client only)
pub fn randomDisplayTick(_: *Block, _: *World, _: i32, _: i32, _: i32, _: *java.Random) void {}

/// java: Block.onBlockDestroyedByPlayer(LWorld;IIII)V
pub fn onBlockDestroyedByPlayer(_: *Block, _: *World, _: i32, _: i32, _: i32, _: i32) void {}

/// java: Block.onNeighborBlockChange(LWorld;IIII)V
pub fn onNeighborBlockChange(_: *Block, _: *World, _: i32, _: i32, _: i32, _: i32) void {}

/// java: Block.tickRate()I
pub fn tickRate(_: *Block) i32 {
    return 10;
}

/// java: Block.onBlockAdded(LWorld;III)V
pub fn onBlockAdded(_: *Block, _: *World, _: i32, _: i32, _: i32) void {}

/// java: Block.onBlockRemoval(LWorld;III)V
pub fn onBlockRemoval(_: *Block, _: *World, _: i32, _: i32, _: i32) void {}

/// java: Block.quantityDropped(Ljava/util/Random;)I
pub fn quantityDropped(_: *Block, _: *java.Random) i32 {
    return 1;
}

/// java: Block.idDropped(ILjava/util/Random;)I
pub fn idDropped(self: *Block, _: i32, _: *java.Random) i32 {
    return self.block_id;
}

/// java: Block.blockStrength(LEntityPlayer;)F
pub fn blockStrength(self: *Block, player: *EntityPlayer) f32 {
    return if (self.block_hardness < 0.0) 0.0 else if (!player.canHarvestBlock(self)) 1.0 / self.block_hardness / 100.0 else player.getCurrentPlayerStrVsBlock(self) / self.block_hardness / 30.0;
}

/// java: Block.dropBlockAsItem(LWorld;IIII)V
pub fn dropBlockAsItem(self: *Block, world: *World, x: i32, y: i32, z: i32, meta: i32) void {
    oop.virtual(Block, "dropBlockAsItemWithChance", self, .{ world, x, y, z, meta, @as(f32, 1.0) });
}

/// java: Block.dropBlockAsItemWithChance(LWorld;IIIIF)V
pub fn dropBlockAsItemWithChance(self: *Block, world: *World, x: i32, y: i32, z: i32, meta: i32, chance: f32) void {
    if (!(if (client) world.multiplayer_world else world.singleplayer_world)) {
        const count = oop.virtual(Block, "quantityDropped", self, .{&world.rand});
        var n: i32 = 0;
        while (n < count) : (n += 1) {
            if (!(world.rand.nextFloat() > chance)) {
                const id = oop.virtual(Block, "idDropped", self, .{ meta, &world.rand });
                if (id > 0) {
                    self.dropBlockAsItem_do(world, x, y, z, .init(id, 1, oop.virtual(Block, "damageDropped", self, .{meta})));
                }
            }
        }
    }
}

/// java: Block.dropBlockAsItem_do(LWorld;IIILItemStack;)V
pub fn dropBlockAsItem_do(_: *Block, world: *World, x: i32, y: i32, z: i32, stack: ItemStack) void {
    if (!(if (client) world.multiplayer_world else world.singleplayer_world)) {
        const spread: f32 = 0.7;
        const dx: f64 = @as(f64, world.rand.nextFloat() * spread) + @as(f64, @as(f32, 1.0) - spread) * 0.5;
        const dy: f64 = @as(f64, world.rand.nextFloat() * spread) + @as(f64, @as(f32, 1.0) - spread) * 0.5;
        const dz: f64 = @as(f64, world.rand.nextFloat() * spread) + @as(f64, @as(f32, 1.0) - spread) * 0.5;
        const item = EntityItem.create(world, @as(f64, @floatFromInt(x)) + dx, @as(f64, @floatFromInt(y)) + dy, @as(f64, @floatFromInt(z)) + dz, stack);
        item.delay_before_can_pickup = 10;
        _ = world.entityJoinedWorld(oop.cast(Entity, item));
    }
}

/// java: Block.damageDropped(I)I
pub fn damageDropped(_: *Block, _: i32) i32 {
    return 0;
}

/// java: Block.getExplosionResistance(LEntity;)F
pub fn getExplosionResistance(self: *Block, _: ?*Entity) f32 {
    return self.block_resistance / 5.0;
}

/// java: Block.collisionRayTrace(LWorld;IIILVec3D;LVec3D;)LMovingObjectPosition;
pub fn collisionRayTrace(self: *Block, world: *World, x: i32, y: i32, z: i32, from: Vec3D, to: Vec3D) ?MovingObjectPosition {
    oop.virtual(Block, "setBlockBoundsBasedOnState", self, .{ world.blockAccess(), x, y, z });
    const fx: f64 = @floatFromInt(x);
    const fy: f64 = @floatFromInt(y);
    const fz: f64 = @floatFromInt(z);
    const start = from.addVector(-fx, -fy, -fz);
    const end = to.addVector(-fx, -fy, -fz);
    var hit_x_min = start.getIntermediateWithXValue(end, self.min_x);
    var hit_x_max = start.getIntermediateWithXValue(end, self.max_x);
    var hit_y_min = start.getIntermediateWithYValue(end, self.min_y);
    var hit_y_max = start.getIntermediateWithYValue(end, self.max_y);
    var hit_z_min = start.getIntermediateWithZValue(end, self.min_z);
    var hit_z_max = start.getIntermediateWithZValue(end, self.max_z);
    if (!self.isVecInsideYZBounds(hit_x_min)) {
        hit_x_min = null;
    }

    if (!self.isVecInsideYZBounds(hit_x_max)) {
        hit_x_max = null;
    }

    if (!self.isVecInsideXZBounds(hit_y_min)) {
        hit_y_min = null;
    }

    if (!self.isVecInsideXZBounds(hit_y_max)) {
        hit_y_max = null;
    }

    if (!self.isVecInsideXYBounds(hit_z_min)) {
        hit_z_min = null;
    }

    if (!self.isVecInsideXYBounds(hit_z_max)) {
        hit_z_max = null;
    }

    // Java compares the chosen vector to each candidate by reference; each candidate is its
    // own object, so the face is the one of the candidate that was chosen last.
    const candidates = [_]?Vec3D{ hit_x_min, hit_x_max, hit_y_min, hit_y_max, hit_z_min, hit_z_max };
    const faces = [_]i8{ 4, 5, 0, 1, 2, 3 };
    var best: ?Vec3D = null;
    var face: i8 = -1;
    for (candidates, faces) |candidate, candidate_face| {
        if (candidate != null and (best == null or start.distanceTo(candidate.?) < start.distanceTo(best.?))) {
            best = candidate;
            face = candidate_face;
        }
    }

    if (best == null) {
        return null;
    } else {
        const p = best.?.addVector(fx, fy, fz);
        return .initTile(x, y, z, face, p);
    }
}

/// java: Block.isVecInsideYZBounds(LVec3D;)Z
fn isVecInsideYZBounds(self: *Block, v: ?Vec3D) bool {
    return if (v == null) false else v.?.y_coord >= self.min_y and v.?.y_coord <= self.max_y and v.?.z_coord >= self.min_z and v.?.z_coord <= self.max_z;
}

/// java: Block.isVecInsideXZBounds(LVec3D;)Z
fn isVecInsideXZBounds(self: *Block, v: ?Vec3D) bool {
    return if (v == null) false else v.?.x_coord >= self.min_x and v.?.x_coord <= self.max_x and v.?.z_coord >= self.min_z and v.?.z_coord <= self.max_z;
}

/// java: Block.isVecInsideXYBounds(LVec3D;)Z
fn isVecInsideXYBounds(self: *Block, v: ?Vec3D) bool {
    return if (v == null) false else v.?.x_coord >= self.min_x and v.?.x_coord <= self.max_x and v.?.y_coord >= self.min_y and v.?.y_coord <= self.max_y;
}

/// java: Block.onBlockDestroyedByExplosion(LWorld;III)V
pub fn onBlockDestroyedByExplosion(_: *Block, _: *World, _: i32, _: i32, _: i32) void {}

/// java: Block.getRenderBlockPass()I (client only)
pub fn getRenderBlockPass(_: *Block) i32 {
    return 0;
}

/// java: Block.canPlaceBlockOnSide(LWorld;IIII)Z
pub fn canPlaceBlockOnSide(self: *Block, world: *World, x: i32, y: i32, z: i32, _: i32) bool {
    return oop.virtual(Block, "canPlaceBlockAt", self, .{ world, x, y, z });
}

/// java: Block.canPlaceBlockAt(LWorld;III)Z
pub fn canPlaceBlockAt(_: *Block, world: *World, x: i32, y: i32, z: i32) bool {
    const id = world.getBlockId(x, y, z);
    return id == 0 or blocksList[@intCast(id)].?.block_material.getIsGroundCover();
}

/// java: Block.blockActivated(LWorld;IIILEntityPlayer;)Z
pub fn blockActivated(_: *Block, _: *World, _: i32, _: i32, _: i32, _: *EntityPlayer) bool {
    return false;
}

/// java: Block.onEntityWalking(LWorld;IIILEntity;)V
pub fn onEntityWalking(_: *Block, _: *World, _: i32, _: i32, _: i32, _: *Entity) void {}

/// java: Block.onBlockPlaced(LWorld;IIII)V
pub fn onBlockPlaced(_: *Block, _: *World, _: i32, _: i32, _: i32, _: i32) void {}

/// java: Block.onBlockClicked(LWorld;IIILEntityPlayer;)V
pub fn onBlockClicked(_: *Block, _: *World, _: i32, _: i32, _: i32, _: *EntityPlayer) void {}

/// java: Block.velocityToAddToEntity(LWorld;IIILEntity;LVec3D;)V
pub fn velocityToAddToEntity(_: *Block, _: *World, _: i32, _: i32, _: i32, _: *Entity, _: *Vec3D) void {}

/// java: Block.setBlockBoundsBasedOnState(LIBlockAccess;III)V
pub fn setBlockBoundsBasedOnState(_: *Block, _: IBlockAccess, _: i32, _: i32, _: i32) void {}

/// java: Block.getRenderColor(I)I (client only)
pub fn getRenderColor(_: *Block, _: i32) i32 {
    return 16777215;
}

/// java: Block.colorMultiplier(LIBlockAccess;III)I (client only)
pub fn colorMultiplier(_: *Block, _: IBlockAccess, _: i32, _: i32, _: i32) i32 {
    return 16777215;
}

/// java: Block.isPoweringTo(LIBlockAccess;IIII)Z
pub fn isPoweringTo(_: *Block, _: IBlockAccess, _: i32, _: i32, _: i32, _: i32) bool {
    return false;
}

/// java: Block.canProvidePower()Z
pub fn canProvidePower(_: *Block) bool {
    return false;
}

/// java: Block.onEntityCollidedWithBlock(LWorld;IIILEntity;)V
pub fn onEntityCollidedWithBlock(_: *Block, _: *World, _: i32, _: i32, _: i32, _: *Entity) void {}

/// java: Block.isIndirectlyPoweringTo(LWorld;IIII)Z
pub fn isIndirectlyPoweringTo(_: *Block, _: *World, _: i32, _: i32, _: i32, _: i32) bool {
    return false;
}

/// java: Block.setBlockBoundsForItemRender()V (client only)
pub fn setBlockBoundsForItemRender(_: *Block) void {}

/// java: Block.harvestBlock(LWorld;LEntityPlayer;IIII)V
pub fn harvestBlock(self: *Block, world: *World, player: *EntityPlayer, x: i32, y: i32, z: i32, meta: i32) void {
    oop.virtual(EntityPlayer, "addStat", player, .{ StatList.mineBlockStatArray[@intCast(self.block_id)], 1 });
    self.dropBlockAsItem(world, x, y, z, meta);
}

/// java: Block.canBlockStay(LWorld;III)Z
pub fn canBlockStay(_: *Block, _: *World, _: i32, _: i32, _: i32) bool {
    return true;
}

/// java: Block.onBlockPlacedBy(LWorld;IIILEntityLiving;)V
pub fn onBlockPlacedBy(_: *Block, _: *World, _: i32, _: i32, _: i32, _: *EntityLiving) void {}

// The name is always a literal, so "tile." + name is joined at compile time.
/// java: Block.setBlockName(Ljava/lang/String;)LBlock;
pub fn setBlockName(self: *Block, comptime name: []const u8) *Block {
    self.block_name = "tile." ++ name;
    return self;
}

// The concatenation is built in the caller's buffer instead of a new String.
// Server name: getNameLocalizedForStats.
/// java: Block.translateBlockName()Ljava/lang/String;
pub fn translateBlockName(self: *Block, buf: *[name_buf_len]u8) []const u8 {
    const key = std.fmt.bufPrint(buf, "{s}.name", .{self.getBlockName() orelse "null"}) catch unreachable;
    return StatCollector.translateToLocal(key);
}

/// java: Block.getBlockName()Ljava/lang/String;
pub fn getBlockName(self: *Block) ?[]const u8 {
    return self.block_name;
}

/// java: Block.playBlock(LWorld;IIIII)V
pub fn playBlock(_: *Block, _: *World, _: i32, _: i32, _: i32, _: i32, _: i32) void {}

/// java: Block.getEnableStats()Z
pub fn getEnableStats(self: *Block) bool {
    return self.enable_stats;
}

/// java: Block.disableStats()LBlock;
pub fn disableStats(self: *Block) *Block {
    self.enable_stats = false;
    return self;
}

/// java: Block.getMobilityFlag()I
pub fn getMobilityFlag(self: *Block) i32 {
    return self.block_material.getMaterialMobility();
}
