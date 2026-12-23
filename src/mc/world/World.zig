const std = @import("std");

const java = @import("java");
const oop = java.oop;
const client = @import("mc_options").side == .client;

const Block = @import("../block/Block.zig");
const Material = @import("../block/Material.zig");
const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const EnumSkyBlock = @import("../util/EnumSkyBlock.zig").EnumSkyBlock;
const MovingObjectPosition = @import("../util/MovingObjectPosition.zig");
const Vec3D = @import("../util/Vec3D.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const Explosion = @import("Explosion.zig");
const IBlockAccess = @import("IBlockAccess.zig");
const Chunk = @import("Chunk.zig");
const ChunkCoordinates = @import("../util/ChunkCoordinates.zig");
const CreatureClass = @import("EnumCreatureType.zig").CreatureClass;
const MapData = @import("../mapdata/MapData.zig");
const MapStorage = @import("../mapdata/MapStorage.zig");
const WorldInfo = @import("WorldInfo.zig");
const WorldProvider = @import("WorldProvider.zig");

const World = @This();

const TileEntity = IBlockAccess.TileEntity;
const WorldChunkManager = IBlockAccess.WorldChunkManager;

// TODO(port: World): the surface the blocks use. Methods without a marker go to `hooks`, which
// only the parity tests provide.
multiplayer_world: bool = false, // client name
singleplayer_world: bool = false, // server name
finding_spawn_point: bool = false, // server name: worldChunkLoadOverride
rand: java.Random,
editing_blocks: bool = false,
scheduled_updates_are_immediate: bool = false,
random_seed: i64 = 0, // the world info's
hooks: ?Hooks = null,
// Overrides the view the blocks get of this world (tests only).
access: ?IBlockAccess = null,
// `worldProvider.isHellWorld` and canMineBlock until their units are ported (tests only).
hell_world: ?bool = null,
mine_check: ?*const fn (*World, i32, i32, i32) bool = null,
// The field `worldProvider` until its unit is ported (tests only).
provider: ?*WorldProvider = null,
chunk_hooks: ?ChunkHooks = null,
light_hooks: ?LightHooks = null,
spawn_hooks: ?SpawnHooks = null,
skylight_subtracted: i32 = 0,
// TODO(port: World) creates it from the save handler.
map_storage: ?*MapStorage = null,
// TODO(port: World) loads it from the save handler.
world_info: ?*WorldInfo = null,
// `saveHandler.checkSessionLock` until World is ported (tests only).
session_lock: ?*const fn (*World) anyerror!void = null,

// What ChunkCache and MetadataChunkBlock call, apart from `Hooks` (tests only).
pub const LightHooks = struct {
    ptr: *anyopaque,
    vtable: *const VTable,

    pub const VTable = struct {
        getChunkFromChunkCoords: *const fn (*anyopaque, i32, i32) *Chunk,
        canExistingBlockSeeTheSky: *const fn (*anyopaque, i32, i32, i32) bool,
        setLightValue: *const fn (*anyopaque, EnumSkyBlock, i32, i32, i32, i32) void,
        neighborLightPropagationChanged: *const fn (*anyopaque, EnumSkyBlock, i32, i32, i32, i32) void,
    };
};

// What Chunk calls, apart from `Hooks` (tests only).
pub const ChunkHooks = struct {
    ptr: *anyopaque,
    vtable: *const VTable,

    pub const VTable = struct {
        scheduleLightingUpdate: *const fn (*anyopaque, EnumSkyBlock, i32, i32, i32, i32, i32, i32) void,
        markBlocksDirtyVertical: *const fn (*anyopaque, i32, i32, i32, i32) void,
        setBlockTileEntity: *const fn (*anyopaque, i32, i32, i32, ?*TileEntity) void,
        removeBlockTileEntity: *const fn (*anyopaque, i32, i32, i32) void,
        addLoadedTileEntity: *const fn (*anyopaque, *TileEntity) void,
        func_31054_a: *const fn (*anyopaque, []const *TileEntity) void,
        func_636_a: *const fn (*anyopaque, []const *Entity) void,
        func_632_b: *const fn (*anyopaque, []const *Entity) void,
    };
};

// What SpawnerAnimals asks, apart from `Hooks` (tests only).
pub const SpawnHooks = struct {
    ptr: *anyopaque,
    vtable: *const VTable,

    pub const VTable = struct {
        countEntities: *const fn (*anyopaque, CreatureClass) i32,
        getSpawnPoint: *const fn (*anyopaque) ChunkCoordinates,
        getClosestPlayer: *const fn (*anyopaque, f64, f64, f64, f64) ?*EntityPlayer,
        playerEntities: *const fn (*anyopaque) []const *EntityPlayer,
    };
};

pub const Hooks = struct {
    ptr: *anyopaque,
    vtable: *const VTable,

    pub const VTable = struct {
        getBlockId: *const fn (*anyopaque, i32, i32, i32) i32,
        getBlockMetadata: *const fn (*anyopaque, i32, i32, i32) i32,
        getBlockTileEntity: *const fn (*anyopaque, i32, i32, i32) ?*TileEntity,
        setBlock: *const fn (*anyopaque, i32, i32, i32, i32) bool,
        setBlockWithNotify: *const fn (*anyopaque, i32, i32, i32, i32) bool,
        setBlockAndMetadata: *const fn (*anyopaque, i32, i32, i32, i32, i32) bool,
        setBlockAndMetadataWithNotify: *const fn (*anyopaque, i32, i32, i32, i32, i32) bool,
        setBlockMetadata: *const fn (*anyopaque, i32, i32, i32, i32) bool,
        setBlockMetadataWithNotify: *const fn (*anyopaque, i32, i32, i32, i32) void,
        notifyBlocksOfNeighborChange: *const fn (*anyopaque, i32, i32, i32, i32) void,
        markBlocksDirty: *const fn (*anyopaque, i32, i32, i32, i32, i32, i32) void,
        markBlockNeedsUpdate: *const fn (*anyopaque, i32, i32, i32) void,
        scheduleBlockUpdate: *const fn (*anyopaque, i32, i32, i32, i32, i32) void,
        spawnParticle: *const fn (*anyopaque, []const u8, f64, f64, f64, f64, f64, f64) void,
        playSoundEffect: *const fn (*anyopaque, f64, f64, f64, []const u8, f32, f32) void,
        playRecord: *const fn (*anyopaque, ?[]const u8, i32, i32, i32) void,
        playNoteAt: *const fn (*anyopaque, i32, i32, i32, i32, i32) void,
        playAuxSFX: *const fn (*anyopaque, i32, i32, i32, i32, i32) void,
        playAuxSFXFrom: *const fn (*anyopaque, ?*EntityPlayer, i32, i32, i32, i32, i32) void,
        entityJoinedWorld: *const fn (*anyopaque, *Entity) bool,
        playSoundAtEntity: *const fn (*anyopaque, *Entity, []const u8, f32, f32) void,
        getBlockLightValue: *const fn (*anyopaque, i32, i32, i32) i32,
        getFullBlockLightValue: *const fn (*anyopaque, i32, i32, i32) i32,
        getSavedLightValue: *const fn (*anyopaque, EnumSkyBlock, i32, i32, i32) i32,
        canBlockSeeTheSky: *const fn (*anyopaque, i32, i32, i32) bool,
        canBlockBeRainedOn: *const fn (*anyopaque, i32, i32, i32) bool,
        isRaining: *const fn (*anyopaque) bool,
        getWorldTime: *const fn (*anyopaque) i64,
        getLightBrightness: *const fn (*anyopaque, i32, i32, i32) f32,
        getBrightness: *const fn (*anyopaque, i32, i32, i32, i32) f32,
        checkChunksExist: *const fn (*anyopaque, i32, i32, i32, i32, i32, i32) bool,
        getWorldChunkManager: *const fn (*anyopaque) *WorldChunkManager,
        canBlockBePlacedAt: *const fn (*anyopaque, i32, i32, i32, i32, bool, i32) bool,
        rayTraceBlocks_do: *const fn (*anyopaque, Vec3D, Vec3D, bool) ?MovingObjectPosition,
        findTopSolidBlock: *const fn (*anyopaque, i32, i32) i32,
        getHeightValue: *const fn (*anyopaque, i32, i32) i32,
        getEntitiesWithinAABBExcludingEntity: *const fn (*anyopaque, ?*Entity, *AxisAlignedBB) []const *Entity,
    };
};

// Server name: getTopSolidOrLiquidBlock.
pub fn findTopSolidBlock(self: *World, x: i32, z: i32) i32 {
    const h = self.hook();
    return h.vtable.findTopSolidBlock(h.ptr, x, z);
}

pub fn getHeightValue(self: *World, x: i32, z: i32) i32 {
    const h = self.hook();
    return h.vtable.getHeightValue(h.ptr, x, z);
}

fn lightHook(self: *World) LightHooks {
    return self.light_hooks orelse @panic("TODO(port: World)");
}

// TODO(port: World)
pub fn getChunkFromChunkCoords(self: *World, x: i32, z: i32) *Chunk {
    const h = self.lightHook();
    return h.vtable.getChunkFromChunkCoords(h.ptr, x, z);
}

// TODO(port: World)
pub fn canExistingBlockSeeTheSky(self: *World, x: i32, y: i32, z: i32) bool {
    const h = self.lightHook();
    return h.vtable.canExistingBlockSeeTheSky(h.ptr, x, y, z);
}

// TODO(port: World)
pub fn setLightValue(self: *World, kind: EnumSkyBlock, x: i32, y: i32, z: i32, value: i32) void {
    const h = self.lightHook();
    h.vtable.setLightValue(h.ptr, kind, x, y, z, value);
}

// TODO(port: World)
pub fn neighborLightPropagationChanged(self: *World, kind: EnumSkyBlock, x: i32, y: i32, z: i32, value: i32) void {
    const h = self.lightHook();
    h.vtable.neighborLightPropagationChanged(h.ptr, kind, x, y, z, value);
}

// TODO(port: World)
pub fn doChunksNearChunkExist(self: *World, x: i32, y: i32, z: i32, radius: i32) bool {
    return self.checkChunksExist(x -% radius, y -% radius, z -% radius, x +% radius, y +% radius, z +% radius);
}

fn chunkHook(self: *World) ChunkHooks {
    return self.chunk_hooks orelse @panic("TODO(port: World)");
}

fn hook(self: *World) Hooks {
    return self.hooks orelse @panic("TODO(port: World)");
}

pub fn blockAccess(self: *World) IBlockAccess {
    return self.access orelse .from(World, self);
}

// The field `multiplayerWorld` of the Java sources, whatever its side calls it.
pub fn isMultiplayerWorld(self: *const World) bool {
    return if (client) self.multiplayer_world else self.singleplayer_world;
}

// TODO(port: worldprovider) `worldProvider.isHellWorld`.
pub fn isHellWorld(self: *World) bool {
    return self.hell_world orelse @panic("TODO(port: worldprovider)");
}

// TODO(port: World) Java name: func_6466_a (canMineBlock); WorldServer overrides it.
pub fn func_6466_a(self: *World, _: *EntityPlayer, x: i32, y: i32, z: i32) bool {
    const check = self.mine_check orelse @panic("TODO(port: World)");
    return check(self, x, y, z);
}

pub fn getBlockId(self: *World, x: i32, y: i32, z: i32) i32 {
    const h = self.hook();
    return h.vtable.getBlockId(h.ptr, x, y, z);
}

pub fn getBlockMetadata(self: *World, x: i32, y: i32, z: i32) i32 {
    const h = self.hook();
    return h.vtable.getBlockMetadata(h.ptr, x, y, z);
}

pub fn getBlockTileEntity(self: *World, x: i32, y: i32, z: i32) ?*TileEntity {
    const h = self.hook();
    return h.vtable.getBlockTileEntity(h.ptr, x, y, z);
}

pub fn setBlock(self: *World, x: i32, y: i32, z: i32, id: i32) bool {
    const h = self.hook();
    return h.vtable.setBlock(h.ptr, x, y, z, id);
}

pub fn setBlockWithNotify(self: *World, x: i32, y: i32, z: i32, id: i32) bool {
    const h = self.hook();
    return h.vtable.setBlockWithNotify(h.ptr, x, y, z, id);
}

pub fn setBlockAndMetadata(self: *World, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
    const h = self.hook();
    return h.vtable.setBlockAndMetadata(h.ptr, x, y, z, id, meta);
}

pub fn setBlockAndMetadataWithNotify(self: *World, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
    const h = self.hook();
    return h.vtable.setBlockAndMetadataWithNotify(h.ptr, x, y, z, id, meta);
}

pub fn setBlockMetadata(self: *World, x: i32, y: i32, z: i32, meta: i32) bool {
    const h = self.hook();
    return h.vtable.setBlockMetadata(h.ptr, x, y, z, meta);
}

pub fn setBlockMetadataWithNotify(self: *World, x: i32, y: i32, z: i32, meta: i32) void {
    const h = self.hook();
    return h.vtable.setBlockMetadataWithNotify(h.ptr, x, y, z, meta);
}

pub fn notifyBlocksOfNeighborChange(self: *World, x: i32, y: i32, z: i32, id: i32) void {
    const h = self.hook();
    return h.vtable.notifyBlocksOfNeighborChange(h.ptr, x, y, z, id);
}

pub fn markBlocksDirty(self: *World, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32) void {
    const h = self.hook();
    return h.vtable.markBlocksDirty(h.ptr, x0, y0, z0, x1, y1, z1);
}

pub fn markBlockNeedsUpdate(self: *World, x: i32, y: i32, z: i32) void {
    const h = self.hook();
    return h.vtable.markBlockNeedsUpdate(h.ptr, x, y, z);
}

pub fn scheduleBlockUpdate(self: *World, x: i32, y: i32, z: i32, id: i32, delay: i32) void {
    const h = self.hook();
    return h.vtable.scheduleBlockUpdate(h.ptr, x, y, z, id, delay);
}

pub fn spawnParticle(self: *World, name: []const u8, x: f64, y: f64, z: f64, dx: f64, dy: f64, dz: f64) void {
    const h = self.hook();
    return h.vtable.spawnParticle(h.ptr, name, x, y, z, dx, dy, dz);
}

pub fn playSoundEffect(self: *World, x: f64, y: f64, z: f64, name: []const u8, volume: f32, pitch: f32) void {
    const h = self.hook();
    return h.vtable.playSoundEffect(h.ptr, x, y, z, name, volume, pitch);
}

pub fn playRecord(self: *World, name: ?[]const u8, x: i32, y: i32, z: i32) void {
    const h = self.hook();
    return h.vtable.playRecord(h.ptr, name, x, y, z);
}

pub fn playNoteAt(self: *World, x: i32, y: i32, z: i32, instrument: i32, note: i32) void {
    const h = self.hook();
    return h.vtable.playNoteAt(h.ptr, x, y, z, instrument, note);
}

// Java name: func_28106_e.
pub fn playAuxSFX(self: *World, event: i32, x: i32, y: i32, z: i32, data: i32) void {
    const h = self.hook();
    return h.vtable.playAuxSFX(h.ptr, event, x, y, z, data);
}

// Java name: func_28107_a.
pub fn playAuxSFXFrom(self: *World, player: ?*EntityPlayer, event: i32, x: i32, y: i32, z: i32, data: i32) void {
    const h = self.hook();
    return h.vtable.playAuxSFXFrom(h.ptr, player, event, x, y, z, data);
}

pub fn entityJoinedWorld(self: *World, entity: *Entity) bool {
    const h = self.hook();
    return h.vtable.entityJoinedWorld(h.ptr, entity);
}

pub fn playSoundAtEntity(self: *World, entity: *Entity, name: []const u8, volume: f32, pitch: f32) void {
    const h = self.hook();
    return h.vtable.playSoundAtEntity(h.ptr, entity, name, volume, pitch);
}

pub fn getBlockLightValue(self: *World, x: i32, y: i32, z: i32) i32 {
    const h = self.hook();
    return h.vtable.getBlockLightValue(h.ptr, x, y, z);
}

pub fn getFullBlockLightValue(self: *World, x: i32, y: i32, z: i32) i32 {
    const h = self.hook();
    return h.vtable.getFullBlockLightValue(h.ptr, x, y, z);
}

pub fn getSavedLightValue(self: *World, kind: EnumSkyBlock, x: i32, y: i32, z: i32) i32 {
    const h = self.hook();
    return h.vtable.getSavedLightValue(h.ptr, kind, x, y, z);
}

pub fn canBlockSeeTheSky(self: *World, x: i32, y: i32, z: i32) bool {
    const h = self.hook();
    return h.vtable.canBlockSeeTheSky(h.ptr, x, y, z);
}

pub fn canBlockBeRainedOn(self: *World, x: i32, y: i32, z: i32) bool {
    const h = self.hook();
    return h.vtable.canBlockBeRainedOn(h.ptr, x, y, z);
}

// Java name: func_27161_C.
pub fn isRaining(self: *World) bool {
    const h = self.hook();
    return h.vtable.isRaining(h.ptr);
}

pub fn getWorldTime(self: *World) i64 {
    const h = self.hook();
    return h.vtable.getWorldTime(h.ptr);
}

pub fn getLightBrightness(self: *World, x: i32, y: i32, z: i32) f32 {
    const h = self.hook();
    return h.vtable.getLightBrightness(h.ptr, x, y, z);
}

pub fn getBrightness(self: *World, x: i32, y: i32, z: i32, min_light: i32) f32 {
    const h = self.hook();
    return h.vtable.getBrightness(h.ptr, x, y, z, min_light);
}

pub fn checkChunksExist(self: *World, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32) bool {
    const h = self.hook();
    return h.vtable.checkChunksExist(h.ptr, x0, y0, z0, x1, y1, z1);
}

pub fn getWorldChunkManager(self: *World) *WorldChunkManager {
    const h = self.hook();
    return h.vtable.getWorldChunkManager(h.ptr);
}

pub fn canBlockBePlacedAt(self: *World, id: i32, x: i32, y: i32, z: i32, ignore_box: bool, face: i32) bool {
    const h = self.hook();
    return h.vtable.canBlockBePlacedAt(h.ptr, id, x, y, z, ignore_box, face);
}

pub fn rayTraceBlocks_do(self: *World, from: Vec3D, to: Vec3D, liquids: bool) ?MovingObjectPosition {
    const h = self.hook();
    return h.vtable.rayTraceBlocks_do(h.ptr, from, to, liquids);
}

/// java: World.isAirBlock(III)Z
pub fn isAirBlock(self: *World, x: i32, y: i32, z: i32) bool {
    return self.getBlockId(x, y, z) == 0;
}

/// java: World.getBlockMaterial(III)LMaterial;
pub fn getBlockMaterial(self: *World, x: i32, y: i32, z: i32) *Material {
    const id = self.getBlockId(x, y, z);
    return if (id == 0) Material.air else Block.blocksList[@intCast(id)].?.block_material;
}

/// java: World.isBlockOpaqueCube(III)Z (client only)
pub fn isBlockOpaqueCube(self: *World, x: i32, y: i32, z: i32) bool {
    const block = Block.blocksList[@intCast(self.getBlockId(x, y, z))];
    return if (block == null) false else oop.virtual(Block, "isOpaqueCube", block.?, .{});
}

/// java: World.isBlockNormalCube(III)Z
pub fn isBlockNormalCube(self: *World, x: i32, y: i32, z: i32) bool {
    const block = Block.blocksList[@intCast(self.getBlockId(x, y, z))];
    return if (block == null) false else block.?.block_material.getIsTranslucent() and oop.virtual(Block, "renderAsNormalBlock", block.?, .{});
}

/// java: World.isBlockProvidingPowerTo(IIII)Z
pub fn isBlockProvidingPowerTo(self: *World, x: i32, y: i32, z: i32, face: i32) bool {
    const id = self.getBlockId(x, y, z);
    return if (id == 0) false else oop.virtual(Block, "isIndirectlyPoweringTo", Block.blocksList[@intCast(id)].?, .{ self, x, y, z, face });
}

/// java: World.isBlockGettingPowered(III)Z
pub fn isBlockGettingPowered(self: *World, x: i32, y: i32, z: i32) bool {
    return self.isBlockProvidingPowerTo(x, y - 1, z, 0) or
        self.isBlockProvidingPowerTo(x, y + 1, z, 1) or
        self.isBlockProvidingPowerTo(x, y, z - 1, 2) or
        self.isBlockProvidingPowerTo(x, y, z + 1, 3) or
        self.isBlockProvidingPowerTo(x - 1, y, z, 4) or
        self.isBlockProvidingPowerTo(x + 1, y, z, 5);
}

/// java: World.isBlockIndirectlyProvidingPowerTo(IIII)Z
pub fn isBlockIndirectlyProvidingPowerTo(self: *World, x: i32, y: i32, z: i32, face: i32) bool {
    if (self.isBlockNormalCube(x, y, z)) {
        return self.isBlockGettingPowered(x, y, z);
    } else {
        const id = self.getBlockId(x, y, z);
        return if (id == 0) false else oop.virtual(Block, "isPoweringTo", Block.blocksList[@intCast(id)].?, .{ self.blockAccess(), x, y, z, face });
    }
}

/// java: World.isBlockIndirectlyGettingPowered(III)Z
pub fn isBlockIndirectlyGettingPowered(self: *World, x: i32, y: i32, z: i32) bool {
    return self.isBlockIndirectlyProvidingPowerTo(x, y - 1, z, 0) or
        self.isBlockIndirectlyProvidingPowerTo(x, y + 1, z, 1) or
        self.isBlockIndirectlyProvidingPowerTo(x, y, z - 1, 2) or
        self.isBlockIndirectlyProvidingPowerTo(x, y, z + 1, 3) or
        self.isBlockIndirectlyProvidingPowerTo(x - 1, y, z, 4) or
        self.isBlockIndirectlyProvidingPowerTo(x + 1, y, z, 5);
}

pub fn playAuxSFXFromPlayer(_: *World, _: ?*EntityPlayer, _: i32, _: i32, _: i32, _: i32, _: i32) void {
    @panic("TODO(port: BlockDoor)");
}

// TODO(port: World) the AABB entity queries below are not ported yet; the smallest form this unit
// needs is the list of entities found, so nothing is ever near a block until they are.
pub fn getEntitiesWithinAABBExcludingEntity(self: *World, excluded: ?*Entity, box: *AxisAlignedBB) []const *Entity {
    const h = self.hook();
    return h.vtable.getEntitiesWithinAABBExcludingEntity(h.ptr, excluded, box);
}

pub fn getEntitiesWithinAABB(_: *World, _: anytype, _: anytype) []const *Entity {
    @panic("TODO(port: World)");
}

pub fn getClosestPlayer(self: *World, x: f64, y: f64, z: f64, radius: f64) ?*EntityPlayer {
    const h = self.spawnHook();
    return h.vtable.getClosestPlayer(h.ptr, x, y, z, radius);
}

pub fn countEntities(self: *World, class: CreatureClass) i32 {
    const h = self.spawnHook();
    return h.vtable.countEntities(h.ptr, class);
}

pub fn getSpawnPoint(self: *World) ChunkCoordinates {
    const h = self.spawnHook();
    return h.vtable.getSpawnPoint(h.ptr);
}

fn spawnHook(self: *World) SpawnHooks {
    return self.spawn_hooks orelse @panic("TODO(port: World)");
}

pub fn setBlockTileEntity(self: *World, x: i32, y: i32, z: i32, tile: ?*TileEntity) void {
    const h = self.chunkHook();
    h.vtable.setBlockTileEntity(h.ptr, x, y, z, tile);
}

pub fn scheduleLightingUpdate(self: *World, kind: EnumSkyBlock, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32) void {
    const h = self.chunkHook();
    h.vtable.scheduleLightingUpdate(h.ptr, kind, x0, y0, z0, x1, y1, z1);
}

pub fn markBlocksDirtyVertical(self: *World, x: i32, z: i32, y0: i32, y1: i32) void {
    const h = self.chunkHook();
    h.vtable.markBlocksDirtyVertical(h.ptr, x, z, y0, y1);
}

// `loadedTileEntityList.add`.
pub fn addLoadedTileEntity(self: *World, tile: *TileEntity) void {
    const h = self.chunkHook();
    h.vtable.addLoadedTileEntity(h.ptr, tile);
}

// TODO(port: World) adds the tile entities of a loaded chunk.
pub fn func_31054_a(self: *World, tiles: []const *TileEntity) void {
    const h = self.chunkHook();
    h.vtable.func_31054_a(h.ptr, tiles);
}

// TODO(port: World) adds the entities of a loaded chunk.
pub fn func_636_a(self: *World, entities: []const *Entity) void {
    const h = self.chunkHook();
    h.vtable.func_636_a(h.ptr, entities);
}

// TODO(port: World) unloads the entities of a chunk.
pub fn func_632_b(self: *World, entities: []const *Entity) void {
    const h = self.chunkHook();
    h.vtable.func_632_b(h.ptr, entities);
}

pub fn func_698_b(_: *World, _: i32, _: i32, _: i32, _: *TileEntity) void {
    @panic("TODO(port: World)");
}

pub fn removeBlockTileEntity(self: *World, x: i32, y: i32, z: i32) void {
    const h = self.chunkHook();
    h.vtable.removeBlockTileEntity(h.ptr, x, y, z);
}

// TODO(port: worldprovider) `worldProvider.canRespawnHere`.
pub fn canRespawnHere(_: *World) bool {
    @panic("TODO(port: worldprovider)");
}

/// java: World.newExplosion(LEntity;DDDFZ)LExplosion;
pub fn newExplosion(self: *World, exploder: ?*Entity, x: f64, y: f64, z: f64, size: f32, flaming: bool) void {
    const gpa = std.heap.smp_allocator;
    var explosion: Explosion = .init(self, exploder, x, y, z, size);
    defer explosion.deinit(gpa);
    explosion.is_flaming = flaming;
    explosion.doExplosionA(gpa) catch @panic("out of memory");
    explosion.doExplosionB(gpa, true) catch @panic("out of memory");
}

/// java: World.func_675_a(LVec3D;LAxisAlignedBB;)F
pub fn func_675_a(self: *World, target: Vec3D, box: *const AxisAlignedBB) f32 {
    const step_x: f64 = 1.0 / ((box.max_x - box.min_x) * 2.0 + 1.0);
    const step_y: f64 = 1.0 / ((box.max_y - box.min_y) * 2.0 + 1.0);
    const step_z: f64 = 1.0 / ((box.max_z - box.min_z) * 2.0 + 1.0);
    var clear: i32 = 0;
    var total: i32 = 0;
    var a: f32 = 0.0;
    while (a <= 1.0) : (a = @floatCast(@as(f64, a) + step_x)) {
        var b: f32 = 0.0;
        while (b <= 1.0) : (b = @floatCast(@as(f64, b) + step_y)) {
            var c: f32 = 0.0;
            while (c <= 1.0) : (c = @floatCast(@as(f64, c) + step_z)) {
                const x = box.min_x + (box.max_x - box.min_x) * @as(f64, a);
                const y = box.min_y + (box.max_y - box.min_y) * @as(f64, b);
                const z = box.min_z + (box.max_z - box.min_z) * @as(f64, c);
                // rayTraceBlocks in Java: the same trace with liquids off.
                if (self.rayTraceBlocks_do(.createVector(x, y, z), target, false) == null) clear +%= 1;
                total +%= 1;
            }
        }
    }
    return @as(f32, @floatFromInt(clear)) / @as(f32, @floatFromInt(total));
}

// TODO(port: World) the field `playerEntities`.
pub fn playerEntities(self: *World) []const *EntityPlayer {
    const h = self.spawnHook();
    return h.vtable.playerEntities(h.ptr);
}

pub fn worldInfo(self: *World) *WorldInfo {
    return self.world_info orelse @panic("TODO(port: World)");
}

// TODO(port: World)
pub fn checkSessionLock(self: *World) anyerror!void {
    if (self.session_lock) |lock| return lock(self);
    @panic("TODO(port: World)");
}

pub fn worldProvider(self: *World) *WorldProvider {
    return self.provider orelse @panic("TODO(port: worldprovider)");
}

pub fn mapStorage(self: *World) *MapStorage {
    return self.map_storage orelse @panic("TODO(port: World)");
}

pub fn loadItemData(self: *World, comptime T: type, name: []const u8) ?*T {
    const data = self.mapStorage().loadData(T, name) catch @panic("OutOfMemory");
    return oop.cast(T, data orelse return null);
}

pub fn setItemData(self: *World, name: []const u8, data: *MapData) void {
    self.mapStorage().setData(name, &data.base) catch @panic("OutOfMemory");
}

pub fn getUniqueDataId(self: *World, name: []const u8) i32 {
    return self.mapStorage().getUniqueDataId(name) catch @panic("OutOfMemory");
}

pub fn getChunkFromBlockCoords(_: *World, _: i32, _: i32) *Chunk {
    @panic("TODO(port: World)");
}

pub fn getRandomSeed(self: *const World) i64 {
    return self.random_seed;
}

pub fn onBlockHit(_: *World, _: *EntityPlayer, _: i32, _: i32, _: i32, _: i32) bool {
    @panic("TODO(port: client-1)");
}

pub fn func_28106_e(_: *World, _: i32, _: i32, _: i32, _: i32, _: i32) void {
    @panic("TODO(port: client-1)");
}
