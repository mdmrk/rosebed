const std = @import("std");

const java = @import("java");
const oop = java.oop;
const int = java.int;
const client = @import("mc_options").side == .client;

const Block = @import("../block/Block.zig");
const BlockFluid = @import("../block/BlockFluid.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const Entity = @import("../entity/Entity.zig");
const EntityLightningBolt = @import("../entity/EntityLightningBolt.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const MapData = @import("../mapdata/MapData.zig");
const MapStorage = @import("../mapdata/MapStorage.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const ChunkCoordIntPair = @import("../util/ChunkCoordIntPair.zig");
const ChunkCoordinates = @import("../util/ChunkCoordinates.zig");
const EnumSkyBlock = @import("../util/EnumSkyBlock.zig").EnumSkyBlock;
const IProgressUpdate = @import("../util/IProgressUpdate.zig");
const MathHelper = @import("../util/MathHelper.zig");
const MovingObjectPosition = @import("../util/MovingObjectPosition.zig");
const NextTickListEntry = @import("../util/NextTickListEntry.zig");
const Vec3D = @import("../util/Vec3D.zig");
const Chunk = @import("Chunk.zig");
const ChunkCache = @import("ChunkCache.zig");
const ChunkProvider = @import("ChunkProvider.zig");
const ChunkProviderLoadOrGenerate = @import("ChunkProviderLoadOrGenerate.zig");
const CreatureClass = @import("EnumCreatureType.zig").CreatureClass;
const Explosion = @import("Explosion.zig");
const IBlockAccess = @import("IBlockAccess.zig");
const Pathfinder = @import("../entity/Pathfinder.zig");
const PathEntity = @import("../entity/PathEntity.zig");
const IChunkProvider = @import("IChunkProvider.zig");
const ISaveHandler = @import("ISaveHandler.zig");
const IWorldAccess = @import("IWorldAccess.zig");
const MetadataChunkBlock = @import("MetadataChunkBlock.zig");
const SpawnerAnimals = @import("SpawnerAnimals.zig");
const WorldInfo = @import("WorldInfo.zig");
const WorldProvider = @import("WorldProvider.zig");
const WorldClient = @import("WorldClient.zig");

const World = @This();

const TileEntity = IBlockAccess.TileEntity;
const WorldChunkManager = IBlockAccess.WorldChunkManager;

pub const Kind = enum {
    plain,
    server,
    server_multi,
    client,

    pub fn Type(comptime k: Kind) type {
        return switch (k) {
            .plain => World,
            .server => @import("WorldServer.zig"),
            .server_multi => @import("WorldServerMulti.zig"),
            .client => WorldClient,
        };
    }
};

const TickContext = struct {
    pub fn hashCode(k: *NextTickListEntry) i32 {
        return k.hashCode();
    }
    pub fn equals(a: *NextTickListEntry, b: *NextTickListEntry) bool {
        return a.equals(b.*);
    }
};

const ChunkContext = struct {
    pub fn hashCode(k: ChunkCoordIntPair) i32 {
        return k.hashCode();
    }
    pub fn equals(a: ChunkCoordIntPair, b: ChunkCoordIntPair) bool {
        return a.equals(b);
    }
};

/// java: World.<clinit>()V
pub var lighting_updates_scheduled: i32 = 0;

// Stands in for the garbage collector: the world owns its lists and what its constructor makes.
gpa: std.mem.Allocator = std.heap.smp_allocator,
kind: Kind = .plain,
multiplayer_world: bool = false, // client name
singleplayer_world: bool = false, // server name
finding_spawn_point: bool = false, // server name: worldChunkLoadOverride
rand: java.Random,
editing_blocks: bool = false,
scheduled_updates_are_immediate: bool = false,
lighting_to_update: std.ArrayList(MetadataChunkBlock) = .empty,
loaded_entity_list: std.ArrayList(*Entity) = .empty,
unloaded_entity_list: std.ArrayList(*Entity) = .empty,
// The TreeSet, sorted with its first element last.
scheduled_tick_tree_set: std.ArrayList(*NextTickListEntry) = .empty,
scheduled_tick_set: java.HashSet(*NextTickListEntry, TickContext) = .empty,
loaded_tile_entity_list: std.ArrayList(*TileEntity) = .empty,
field_30900_e: std.ArrayList(*TileEntity) = .empty,
player_entities: std.ArrayList(*EntityPlayer) = .empty,
weather_effects: std.ArrayList(*Entity) = .empty,
field_1019_f: i64 = 16777215,
skylight_subtracted: i32 = 0,
field_9437_g: i32 = 0,
prev_raining_strength: f32 = 0,
raining_strength: f32 = 0,
prev_thundering_strength: f32 = 0,
thundering_strength: f32 = 0,
field_27168_f: i32 = 0,
field_27172_i: i32 = 0,
lock_timestamp: i64 = 0,
autosave_period: i32 = 40,
difficulty_setting: i32 = 0,
is_new_world: bool = false,
provider: ?*WorldProvider = null,
world_accesses: std.ArrayList(IWorldAccess) = .empty,
chunk_provider: ?IChunkProvider = null,
// The provider `getChunkProvider` made, for `deinit`.
owned_chunk_provider: ?*ChunkProvider = null,
// Set by the constructors, which take the provider over.
owns_provider: bool = false,
save_handler: ?ISaveHandler = null,
world_info: ?*WorldInfo = null,
all_players_sleeping: bool = false,
map_storage: ?*MapStorage = null,
colliding_bounding_boxes: std.ArrayList(*AxisAlignedBB) = .empty,
field_31055_l: bool = false,
lighting_updates_counter: i32 = 0,
spawn_hostile_mobs: bool = true,
spawn_peaceful_mobs: bool = true,
positions_to_update: java.HashSet(ChunkCoordIntPair, ChunkContext) = .empty,
sound_counter: i32 = 0,
field_1012_m: std.ArrayList(*Entity) = .empty,
// Stands in for the world info's seed while there is none (tests only).
random_seed: i64 = 0,
// The hooks and overrides below answer in place of the real methods (tests only).
hooks: ?Hooks = null,
access: ?IBlockAccess = null,
hell_world: ?bool = null,
mine_check: ?*const fn (*World, i32, i32, i32) bool = null,
chunk_hooks: ?ChunkHooks = null,
light_hooks: ?LightHooks = null,
spawn_hooks: ?SpawnHooks = null,
session_lock: ?*const fn (*World) anyerror!void = null,
// Stands for the path finding overrides of the parity tests; a null target means a block.
path_hook: ?*const fn (*World, *Entity, ?*Entity, i32, i32, i32, f32) ?*PathEntity = null,
explosion_hook: ?*const fn (*World, ?*Entity, f64, f64, f64, f32, bool) void = null,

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

// The fields every constructor starts from.
pub fn initFields(gpa: std.mem.Allocator, io: std.Io) World {
    var seeder = java.Random.initUnseeded();
    var self: World = .{ .gpa = gpa, .rand = java.Random.initUnseeded() };
    self.field_9437_g = seeder.nextInt();
    self.lock_timestamp = @intCast(@divFloor(std.Io.Clock.now(.real, io).nanoseconds, std.time.ns_per_ms));
    self.sound_counter = self.rand.nextIntBound(12000);
    return self;
}

fn create(gpa: std.mem.Allocator, io: std.Io) !*World {
    const self = try gpa.create(World);
    self.* = initFields(gpa, io);
    return self;
}

pub fn deinit(self: *World) void {
    const gpa = self.gpa;
    self.deinitContents();
    gpa.destroy(self);
}

// Frees what a constructor made, not the object itself.
pub fn deinitContents(self: *World) void {
    const gpa = self.gpa;
    if (self.owned_chunk_provider) |p| {
        p.deinit();
        gpa.destroy(p);
    }
    if (self.owns_provider) self.provider.?.destroy();
    if (self.map_storage) |m| {
        m.deinit();
        gpa.destroy(m);
    }
    if (self.world_info) |i| {
        i.deinit();
        gpa.destroy(i);
    }
    self.deinitLists();
}

// Frees the containers only: the entities, tile entities, chunks and the rest belong to others.
pub fn deinitLists(self: *World) void {
    const gpa = self.gpa;
    for (self.scheduled_tick_tree_set.items) |entry| gpa.destroy(entry);
    self.scheduled_tick_tree_set.deinit(gpa);
    self.scheduled_tick_set.deinit(gpa);
    self.lighting_to_update.deinit(gpa);
    self.loaded_entity_list.deinit(gpa);
    self.unloaded_entity_list.deinit(gpa);
    self.loaded_tile_entity_list.deinit(gpa);
    self.field_30900_e.deinit(gpa);
    self.player_entities.deinit(gpa);
    self.weather_effects.deinit(gpa);
    self.world_accesses.deinit(gpa);
    self.colliding_bounding_boxes.deinit(gpa);
    self.positions_to_update.deinit(gpa);
    self.field_1012_m.deinit(gpa);
}

fn makeMapStorage(self: *World, io: std.Io) !void {
    const storage = try self.gpa.create(MapStorage);
    storage.* = .init(self.gpa, io, self.save_handler);
    self.map_storage = storage;
}

fn ownWorldInfo(self: *World, info_in: WorldInfo) !void {
    var info = info_in;
    errdefer info.deinit();
    const owned = try self.gpa.create(WorldInfo);
    owned.* = info;
    self.world_info = owned;
}

/// java: World.<init>(LISaveHandler;Ljava/lang/String;J)V (client only)
pub fn initSeed(gpa: std.mem.Allocator, io: std.Io, save_handler: ISaveHandler, name: []const u8, seed: i64) !*World {
    return init(gpa, io, save_handler, name, seed, null);
}

/// java: World.<init>(LISaveHandler;Ljava/lang/String;JLWorldProvider;)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, save_handler: ISaveHandler, name: []const u8, seed: i64, provider: ?*WorldProvider) !*World {
    const self = try create(gpa, io);
    errdefer self.deinit();
    try self.construct(io, save_handler, name, seed, provider);
    return self;
}

// The body of that constructor, in place for a subclass.
pub fn construct(self: *World, io: std.Io, save_handler: ISaveHandler, name: []const u8, seed: i64, provider: ?*WorldProvider) !void {
    const gpa = self.gpa;
    self.save_handler = save_handler;
    try self.makeMapStorage(io);
    if (try save_handler.loadWorldInfo()) |info| try self.ownWorldInfo(info);
    self.is_new_world = self.world_info == null;
    if (provider) |p| {
        self.provider = p;
    } else if (self.world_info != null and self.world_info.?.getDimension() == -1) {
        self.provider = (try WorldProvider.getProviderForDimension(gpa, -1)).?;
    } else {
        self.provider = (try WorldProvider.getProviderForDimension(gpa, 0)).?;
    }
    self.owns_provider = true;

    var fresh = false;
    if (self.world_info == null) {
        try self.ownWorldInfo(try WorldInfo.initSeed(gpa, seed, name));
        fresh = true;
    } else {
        try self.world_info.?.setWorldName(name);
    }

    try self.worldProvider().registerWorld(self);
    self.chunk_provider = try oop.virtual(World, "getChunkProvider", self, .{});
    if (fresh) self.getInitialSpawnLocation();

    self.calculateInitialSkylight();
    self.func_27163_E();
}

/// java: World.<init>(LISaveHandler;Ljava/lang/String;LWorldProvider;J)V (client only)
pub fn initWithProvider(gpa: std.mem.Allocator, io: std.Io, save_handler: ISaveHandler, name: []const u8, provider: *WorldProvider, seed: i64) !*World {
    const self = try create(gpa, io);
    errdefer self.deinit();
    try self.constructWithProvider(io, save_handler, name, provider, seed);
    return self;
}

// The body of that constructor, in place for a subclass.
pub fn constructWithProvider(self: *World, io: std.Io, save_handler: ISaveHandler, name: []const u8, provider: *WorldProvider, seed: i64) !void {
    self.save_handler = save_handler;
    try self.ownWorldInfo(try WorldInfo.initSeed(self.gpa, seed, name));
    self.provider = provider;
    self.owns_provider = true;
    try self.makeMapStorage(io);
    try provider.registerWorld(self);
    self.chunk_provider = try oop.virtual(World, "getChunkProvider", self, .{});
    self.calculateInitialSkylight();
    self.func_27163_E();
}

/// java: World.<init>(LWorld;LWorldProvider;)V (client only)
pub fn initCopy(gpa: std.mem.Allocator, io: std.Io, other: *World, provider: *WorldProvider) !*World {
    const self = try create(gpa, io);
    errdefer self.deinit();
    self.lock_timestamp = other.lock_timestamp;
    self.save_handler = other.save_handler;
    try self.ownWorldInfo(try WorldInfo.initCopy(gpa, other.worldInfo()));
    try self.makeMapStorage(io);
    self.provider = provider;
    self.owns_provider = true;
    try provider.registerWorld(self);
    self.chunk_provider = try oop.virtual(World, "getChunkProvider", self, .{});
    self.calculateInitialSkylight();
    self.func_27163_E();
    return self;
}

/// java: World.getChunkProvider()LIChunkProvider;
pub fn getChunkProvider(self: *World) anyerror!IChunkProvider {
    const loader = try self.save_handler.?.getChunkLoader(self.worldProvider());
    const made = try self.gpa.create(ChunkProvider);
    errdefer self.gpa.destroy(made);
    made.* = try ChunkProvider.init(self.gpa, self, loader, try oop.virtual(WorldProvider, "getChunkProvider", self.worldProvider(), .{}));
    self.owned_chunk_provider = made;
    return made.iface();
}

/// java: World.getWorldChunkManager()LWorldChunkManager;
pub fn getWorldChunkManager(self: *World) *WorldChunkManager {
    if (self.hooks) |h| return h.vtable.getWorldChunkManager(h.ptr);
    return self.worldProvider().worldChunkMgr();
}

/// java: World.getInitialSpawnLocation()V
pub fn getInitialSpawnLocation(self: *World) void {
    self.finding_spawn_point = true;
    var x: i32 = 0;
    const y: i32 = 64;

    var z: i32 = 0;
    while (!oop.virtual(WorldProvider, "canCoordinateBeSpawn", self.worldProvider(), .{ x, z })) : (z +%= self.spread(64)) {
        x +%= self.spread(64);
    }

    self.worldInfo().setSpawn(x, y, z);
    self.finding_spawn_point = false;
}

// `rand.nextInt(n) - rand.nextInt(n)`, the calls in Java's order.
fn spread(self: *World, bound: i32) i32 {
    const first = self.rand.nextIntBound(bound);
    return first -% self.rand.nextIntBound(bound);
}

// The overrides of WorldClient are reached through the public name, so that every caller of
// World dispatches. The `super` function holds the body, and is what `super` means there.
pub fn setSpawnLocation(self: *World) void {
    if (self.kind == .client) return oop.cast(WorldClient, self).setSpawnLocation();
    self.superSetSpawnLocation();
}

/// java: World.setSpawnLocation()V (client only)
pub fn superSetSpawnLocation(self: *World) void {
    if (self.worldInfo().getSpawnY() <= 0) {
        self.worldInfo().setSpawnY(64);
    }

    var x = self.worldInfo().getSpawnX();

    var z = self.worldInfo().getSpawnZ();
    while (self.getFirstUncoveredBlock(x, z) == 0) : (z +%= self.spread(8)) {
        x +%= self.spread(8);
    }

    self.worldInfo().setSpawnX(x);
    self.worldInfo().setSpawnZ(z);
}

/// java: World.getFirstUncoveredBlock(II)I
pub fn getFirstUncoveredBlock(self: *World, x: i32, z: i32) i32 {
    var y: i32 = 63;
    while (!self.isAirBlock(x, y +% 1, z)) : (y +%= 1) {}
    return self.getBlockId(x, y, z);
}

/// java: World.emptyMethod1()V (client only)
pub fn emptyMethod1(_: *World) void {}

/// java: World.spawnPlayerWithLoadedChunks(LEntityPlayer;)V (client only)
pub fn spawnPlayerWithLoadedChunks(self: *World, player: *EntityPlayer) void {
    if (self.worldInfo().getPlayerNBTTagCompound()) |tag| {
        oop.cast(Entity, player).readFromNBT(tag);
        self.worldInfo().setPlayerNBTTagCompound(null);
    }

    if (self.chunk_provider) |provider| {
        // `instanceof ChunkProviderLoadOrGenerate`: the table `from` hands out for that class.
        const chunks: *ChunkProviderLoadOrGenerate = @ptrCast(@alignCast(provider.ptr));
        if (provider.vtable == IChunkProvider.from(ChunkProviderLoadOrGenerate, chunks).vtable) {
            const x = MathHelper.floorFloat(@floatFromInt(int.d2i(player.base.base.pos_x))) >> 4;
            const z = MathHelper.floorFloat(@floatFromInt(int.d2i(player.base.base.pos_z))) >> 4;
            chunks.setCurrentChunkOver(x, z);
        }
    }

    _ = self.entityJoinedWorld(oop.cast(Entity, player));
}

/// java: World.saveWorld(ZLIProgressUpdate;)V
pub fn saveWorld(self: *World, all: bool, progress: ?IProgressUpdate) anyerror!void {
    const chunks = self.chunk_provider.?;
    if (chunks.canSave()) {
        if (progress) |p| p.resetProgressAndMessage("Saving level");

        try self.saveLevel();
        if (progress) |p| p.displayLoadingString("Saving chunks");

        _ = try chunks.saveChunks(all, progress);
    }
}

/// java: World.saveLevel()V
fn saveLevel(self: *World) anyerror!void {
    try self.checkSessionLock();
    try self.save_handler.?.saveWorldInfoAndPlayer(self.worldInfo(), self.player_entities.items);
    self.mapStorage().saveAllData();
}

/// java: World.func_650_a(I)Z (client only)
pub fn func_650_a(self: *World, stage: i32) anyerror!bool {
    const chunks = self.chunk_provider.?;
    if (!chunks.canSave()) {
        return true;
    } else {
        if (stage == 0) try self.saveLevel();

        return chunks.saveChunks(false, null);
    }
}

fn inBounds(x: i32, z: i32) bool {
    return x >= -32000000 and z >= -32000000 and x < 32000000 and z <= 32000000;
}

/// java: World.getBlockId(III)I
pub fn getBlockId(self: *World, x: i32, y: i32, z: i32) i32 {
    if (self.hooks) |h| return h.vtable.getBlockId(h.ptr, x, y, z);
    if (!inBounds(x, z) or y < 0 or y >= 128) return 0;
    return oop.virtual(Chunk, "getBlockID", self.getChunkFromChunkCoords(x >> 4, z >> 4), .{ x & 15, y, z & 15 });
}

/// java: World.isAirBlock(III)Z
pub fn isAirBlock(self: *World, x: i32, y: i32, z: i32) bool {
    return self.getBlockId(x, y, z) == 0;
}

/// java: World.blockExists(III)Z
pub fn blockExists(self: *World, x: i32, y: i32, z: i32) bool {
    return if (y >= 0 and y < 128) self.chunkExists(x >> 4, z >> 4) else false;
}

/// java: World.doChunksNearChunkExist(IIII)Z
pub fn doChunksNearChunkExist(self: *World, x: i32, y: i32, z: i32, radius: i32) bool {
    return self.checkChunksExist(x -% radius, y -% radius, z -% radius, x +% radius, y +% radius, z +% radius);
}

/// java: World.checkChunksExist(IIIIII)Z
pub fn checkChunksExist(self: *World, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32) bool {
    if (self.hooks) |h| return h.vtable.checkChunksExist(h.ptr, x0, y0, z0, x1, y1, z1);
    if (y1 >= 0 and y0 < 128) {
        var x = x0 >> 4;
        while (x <= x1 >> 4) : (x +%= 1) {
            var z = z0 >> 4;
            while (z <= z1 >> 4) : (z +%= 1) {
                if (!self.chunkExists(x, z)) return false;
            }
        }

        return true;
    } else {
        return false;
    }
}

// A world without a provider has no chunks.
/// java: World.chunkExists(II)Z
fn chunkExists(self: *World, x: i32, z: i32) bool {
    const chunks = self.chunk_provider orelse return false;
    return chunks.chunkExists(x, z);
}

/// java: World.getChunkFromBlockCoords(II)LChunk;
pub fn getChunkFromBlockCoords(self: *World, x: i32, z: i32) *Chunk {
    return self.getChunkFromChunkCoords(x >> 4, z >> 4);
}

/// java: World.getChunkFromChunkCoords(II)LChunk;
pub fn getChunkFromChunkCoords(self: *World, x: i32, z: i32) *Chunk {
    if (self.light_hooks) |h| return h.vtable.getChunkFromChunkCoords(h.ptr, x, z);
    return self.chunk_provider.?.provideChunk(self.gpa, x, z) catch |e| std.debug.panic("provideChunk: {t}", .{e});
}

pub fn setBlockAndMetadata(self: *World, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
    if (self.kind == .client) return oop.cast(WorldClient, self).setBlockAndMetadata(x, y, z, id, meta);
    return self.superSetBlockAndMetadata(x, y, z, id, meta);
}

/// java: World.setBlockAndMetadata(IIIII)Z
pub fn superSetBlockAndMetadata(self: *World, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
    if (self.hooks) |h| return h.vtable.setBlockAndMetadata(h.ptr, x, y, z, id, meta);
    if (!inBounds(x, z) or y < 0 or y >= 128) return false;
    const chunk = self.getChunkFromChunkCoords(x >> 4, z >> 4);
    return oop.virtual(Chunk, "setBlockIDWithMetadata", chunk, .{ x & 15, y, z & 15, id, meta });
}

pub fn setBlock(self: *World, x: i32, y: i32, z: i32, id: i32) bool {
    if (self.kind == .client) return oop.cast(WorldClient, self).setBlock(x, y, z, id);
    return self.superSetBlock(x, y, z, id);
}

/// java: World.setBlock(IIII)Z
pub fn superSetBlock(self: *World, x: i32, y: i32, z: i32, id: i32) bool {
    if (self.hooks) |h| return h.vtable.setBlock(h.ptr, x, y, z, id);
    if (!inBounds(x, z) or y < 0 or y >= 128) return false;
    const chunk = self.getChunkFromChunkCoords(x >> 4, z >> 4);
    return oop.virtual(Chunk, "setBlockID", chunk, .{ x & 15, y, z & 15, id });
}

/// java: World.getBlockMaterial(III)LMaterial;
pub fn getBlockMaterial(self: *World, x: i32, y: i32, z: i32) *Material {
    const id = self.getBlockId(x, y, z);
    return if (id == 0) Material.air else Block.blocksList[@intCast(id)].?.block_material;
}

/// java: World.getBlockMetadata(III)I
pub fn getBlockMetadata(self: *World, x: i32, y: i32, z: i32) i32 {
    if (self.hooks) |h| return h.vtable.getBlockMetadata(h.ptr, x, y, z);
    if (!inBounds(x, z) or y < 0 or y >= 128) return 0;
    const chunk = self.getChunkFromChunkCoords(x >> 4, z >> 4);
    return oop.virtual(Chunk, "getBlockMetadata", chunk, .{ x & 15, y, z & 15 });
}

/// java: World.setBlockMetadataWithNotify(IIII)V
pub fn setBlockMetadataWithNotify(self: *World, x: i32, y: i32, z: i32, meta: i32) void {
    if (self.hooks) |h| return h.vtable.setBlockMetadataWithNotify(h.ptr, x, y, z, meta);
    if (oop.virtual(World, "setBlockMetadata", self, .{ x, y, z, meta })) {
        const id = self.getBlockId(x, y, z);
        if (Block.requiresSelfNotify[@intCast(id & 255)]) {
            self.notifyBlockChange(x, y, z, id);
        } else {
            self.notifyBlocksOfNeighborChange(x, y, z, id);
        }
    }
}

pub fn setBlockMetadata(self: *World, x: i32, y: i32, z: i32, meta: i32) bool {
    if (self.kind == .client) return oop.cast(WorldClient, self).setBlockMetadata(x, y, z, meta);
    return self.superSetBlockMetadata(x, y, z, meta);
}

/// java: World.setBlockMetadata(IIII)Z
pub fn superSetBlockMetadata(self: *World, x: i32, y: i32, z: i32, meta: i32) bool {
    if (self.hooks) |h| return h.vtable.setBlockMetadata(h.ptr, x, y, z, meta);
    if (!inBounds(x, z) or y < 0 or y >= 128) return false;
    const chunk = self.getChunkFromChunkCoords(x >> 4, z >> 4);
    oop.virtual(Chunk, "setBlockMetadata", chunk, .{ x & 15, y, z & 15, meta });
    return true;
}

/// java: World.setBlockWithNotify(IIII)Z
pub fn setBlockWithNotify(self: *World, x: i32, y: i32, z: i32, id: i32) bool {
    if (self.hooks) |h| return h.vtable.setBlockWithNotify(h.ptr, x, y, z, id);
    if (oop.virtual(World, "setBlock", self, .{ x, y, z, id })) {
        self.notifyBlockChange(x, y, z, id);
        return true;
    } else {
        return false;
    }
}

/// java: World.setBlockAndMetadataWithNotify(IIIII)Z
pub fn setBlockAndMetadataWithNotify(self: *World, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
    if (self.hooks) |h| return h.vtable.setBlockAndMetadataWithNotify(h.ptr, x, y, z, id, meta);
    if (oop.virtual(World, "setBlockAndMetadata", self, .{ x, y, z, id, meta })) {
        self.notifyBlockChange(x, y, z, id);
        return true;
    } else {
        return false;
    }
}

/// java: World.markBlockNeedsUpdate(III)V
pub fn markBlockNeedsUpdate(self: *World, x: i32, y: i32, z: i32) void {
    if (self.hooks) |h| return h.vtable.markBlockNeedsUpdate(h.ptr, x, y, z);
    var i: usize = 0;
    while (i < self.world_accesses.items.len) : (i += 1) {
        self.world_accesses.items[i].markBlockAndNeighborsNeedsUpdate(x, y, z);
    }
}

/// java: World.notifyBlockChange(IIII)V
pub fn notifyBlockChange(self: *World, x: i32, y: i32, z: i32, id: i32) void {
    self.markBlockNeedsUpdate(x, y, z);
    self.notifyBlocksOfNeighborChange(x, y, z, id);
}

/// java: World.markBlocksDirtyVertical(IIII)V
pub fn markBlocksDirtyVertical(self: *World, x: i32, z: i32, y0: i32, y1: i32) void {
    if (self.chunk_hooks) |h| return h.vtable.markBlocksDirtyVertical(h.ptr, x, z, y0, y1);
    self.markBlocksDirty(x, @min(y0, y1), z, x, @max(y0, y1), z);
}

/// java: World.markBlockAsNeedsUpdate(III)V
pub fn markBlockAsNeedsUpdate(self: *World, x: i32, y: i32, z: i32) void {
    var i: usize = 0;
    while (i < self.world_accesses.items.len) : (i += 1) {
        self.world_accesses.items[i].markBlockRangeNeedsUpdate(x, y, z, x, y, z);
    }
}

/// java: World.markBlocksDirty(IIIIII)V
pub fn markBlocksDirty(self: *World, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32) void {
    if (self.hooks) |h| return h.vtable.markBlocksDirty(h.ptr, x0, y0, z0, x1, y1, z1);
    var i: usize = 0;
    while (i < self.world_accesses.items.len) : (i += 1) {
        self.world_accesses.items[i].markBlockRangeNeedsUpdate(x0, y0, z0, x1, y1, z1);
    }
}

/// java: World.notifyBlocksOfNeighborChange(IIII)V
pub fn notifyBlocksOfNeighborChange(self: *World, x: i32, y: i32, z: i32, id: i32) void {
    if (self.hooks) |h| return h.vtable.notifyBlocksOfNeighborChange(h.ptr, x, y, z, id);
    self.notifyBlockOfNeighborChange(x -% 1, y, z, id);
    self.notifyBlockOfNeighborChange(x +% 1, y, z, id);
    self.notifyBlockOfNeighborChange(x, y -% 1, z, id);
    self.notifyBlockOfNeighborChange(x, y +% 1, z, id);
    self.notifyBlockOfNeighborChange(x, y, z -% 1, id);
    self.notifyBlockOfNeighborChange(x, y, z +% 1, id);
}

/// java: World.notifyBlockOfNeighborChange(IIII)V
fn notifyBlockOfNeighborChange(self: *World, x: i32, y: i32, z: i32, id: i32) void {
    if (!self.editing_blocks and !self.isMultiplayerWorld()) {
        if (Block.blocksList[@intCast(self.getBlockId(x, y, z))]) |block| {
            oop.virtual(Block, "onNeighborBlockChange", block, .{ self, x, y, z, id });
        }
    }
}

/// java: World.canBlockSeeTheSky(III)Z
pub fn canBlockSeeTheSky(self: *World, x: i32, y: i32, z: i32) bool {
    if (self.hooks) |h| return h.vtable.canBlockSeeTheSky(h.ptr, x, y, z);
    return oop.virtual(Chunk, "canBlockSeeTheSky", self.getChunkFromChunkCoords(x >> 4, z >> 4), .{ x & 15, y, z & 15 });
}

/// java: World.getFullBlockLightValue(III)I
pub fn getFullBlockLightValue(self: *World, x: i32, y: i32, z: i32) i32 {
    if (self.hooks) |h| return h.vtable.getFullBlockLightValue(h.ptr, x, y, z);
    if (y < 0) return 0;
    const chunk = self.getChunkFromChunkCoords(x >> 4, z >> 4);
    return oop.virtual(Chunk, "getBlockLightValue", chunk, .{ x & 15, @min(y, 127), z & 15, 0 });
}

/// java: World.getBlockLightValue(III)I
pub fn getBlockLightValue(self: *World, x: i32, y: i32, z: i32) i32 {
    if (self.hooks) |h| return h.vtable.getBlockLightValue(h.ptr, x, y, z);
    return self.getBlockLightValue_do(x, y, z, true);
}

/// java: World.getBlockLightValue_do(IIIZ)I
pub fn getBlockLightValue_do(self: *World, x: i32, y: i32, z: i32, neighbors: bool) i32 {
    if (!inBounds(x, z)) return 15;
    if (neighbors) {
        const id = self.getBlockId(x, y, z);
        if (id == Blocks.id.stairSingle or id == Blocks.id.tilledField or id == Blocks.id.stairCompactCobblestone or id == Blocks.id.stairCompactPlanks) {
            var light = self.getBlockLightValue_do(x, y +% 1, z, false);
            const east = self.getBlockLightValue_do(x +% 1, y, z, false);
            const west = self.getBlockLightValue_do(x -% 1, y, z, false);
            const south = self.getBlockLightValue_do(x, y, z +% 1, false);
            const north = self.getBlockLightValue_do(x, y, z -% 1, false);
            if (east > light) light = east;
            if (west > light) light = west;
            if (south > light) light = south;
            if (north > light) light = north;
            return light;
        }
    }

    if (y < 0) return 0;
    const chunk = self.getChunkFromChunkCoords(x >> 4, z >> 4);
    return oop.virtual(Chunk, "getBlockLightValue", chunk, .{ x & 15, @min(y, 127), z & 15, self.skylight_subtracted });
}

/// java: World.canExistingBlockSeeTheSky(III)Z
pub fn canExistingBlockSeeTheSky(self: *World, x: i32, y: i32, z: i32) bool {
    if (self.light_hooks) |h| return h.vtable.canExistingBlockSeeTheSky(h.ptr, x, y, z);
    if (!inBounds(x, z)) return false;
    if (y < 0) return false;
    if (y >= 128) return true;
    if (!self.chunkExists(x >> 4, z >> 4)) return false;
    const chunk = self.getChunkFromChunkCoords(x >> 4, z >> 4);
    return oop.virtual(Chunk, "canBlockSeeTheSky", chunk, .{ x & 15, y, z & 15 });
}

/// java: World.getHeightValue(II)I
pub fn getHeightValue(self: *World, x: i32, z: i32) i32 {
    if (self.hooks) |h| return h.vtable.getHeightValue(h.ptr, x, z);
    if (!inBounds(x, z)) return 0;
    if (!self.chunkExists(x >> 4, z >> 4)) return 0;
    return oop.virtual(Chunk, "getHeightValue", self.getChunkFromChunkCoords(x >> 4, z >> 4), .{ x & 15, z & 15 });
}

/// java: World.neighborLightPropagationChanged(LEnumSkyBlock;IIII)V
pub fn neighborLightPropagationChanged(self: *World, kind: EnumSkyBlock, x: i32, y: i32, z: i32, value_in: i32) void {
    if (self.light_hooks) |h| return h.vtable.neighborLightPropagationChanged(h.ptr, kind, x, y, z, value_in);
    var value = value_in;
    if (!self.worldProvider().has_no_sky or kind != .sky) {
        if (self.blockExists(x, y, z)) {
            if (kind == .sky) {
                if (self.canExistingBlockSeeTheSky(x, y, z)) value = 15;
            } else if (kind == .block) {
                const id = self.getBlockId(x, y, z);
                if (Block.lightValue[@intCast(id)] > value) value = Block.lightValue[@intCast(id)];
            }

            if (self.getSavedLightValue(kind, x, y, z) != value) {
                self.scheduleLightingUpdate(kind, x, y, z, x, y, z);
            }
        }
    }
}

/// java: World.getSavedLightValue(LEnumSkyBlock;III)I
pub fn getSavedLightValue(self: *World, kind: EnumSkyBlock, x: i32, y_in: i32, z: i32) i32 {
    if (self.hooks) |h| return h.vtable.getSavedLightValue(h.ptr, kind, x, y_in, z);
    var y = y_in;
    if (y < 0) y = 0;
    if (y >= 128) y = 127;

    if (y >= 0 and y < 128 and inBounds(x, z)) {
        if (!self.chunkExists(x >> 4, z >> 4)) return 0;
        const chunk = self.getChunkFromChunkCoords(x >> 4, z >> 4);
        return oop.virtual(Chunk, "getSavedLightValue", chunk, .{ kind, x & 15, y, z & 15 });
    } else {
        return kind.fields().default_light_value;
    }
}

/// java: World.setLightValue(LEnumSkyBlock;IIII)V
pub fn setLightValue(self: *World, kind: EnumSkyBlock, x: i32, y: i32, z: i32, value: i32) void {
    if (self.light_hooks) |h| return h.vtable.setLightValue(h.ptr, kind, x, y, z, value);
    if (inBounds(x, z) and y >= 0 and y < 128) {
        if (self.chunkExists(x >> 4, z >> 4)) {
            const chunk = self.getChunkFromChunkCoords(x >> 4, z >> 4);
            oop.virtual(Chunk, "setLightValue", chunk, .{ kind, x & 15, y, z & 15, value });

            var i: usize = 0;
            while (i < self.world_accesses.items.len) : (i += 1) {
                self.world_accesses.items[i].markBlockAndNeighborsNeedsUpdate(x, y, z);
            }
        }
    }
}

/// java: World.getBrightness(IIII)F (client only)
pub fn getBrightness(self: *World, x: i32, y: i32, z: i32, min_light: i32) f32 {
    if (self.hooks) |h| return h.vtable.getBrightness(h.ptr, x, y, z, min_light);
    var light = self.getBlockLightValue(x, y, z);
    if (light < min_light) light = min_light;
    return self.worldProvider().light_brightness_table[@intCast(light)];
}

/// java: World.getLightBrightness(III)F
pub fn getLightBrightness(self: *World, x: i32, y: i32, z: i32) f32 {
    if (self.hooks) |h| return h.vtable.getLightBrightness(h.ptr, x, y, z);
    return self.worldProvider().light_brightness_table[@intCast(self.getBlockLightValue(x, y, z))];
}

/// java: World.isDaytime()Z
pub fn isDaytime(self: *World) bool {
    return self.skylight_subtracted < 4;
}

// `rayTraceBlocks_do` with liquids off is the same trace, and the tests hook it.
/// java: World.rayTraceBlocks(LVec3D;LVec3D;)LMovingObjectPosition;
pub fn rayTraceBlocks(self: *World, from: Vec3D, to: Vec3D) ?MovingObjectPosition {
    return self.rayTraceBlocks_do(from, to, false);
}

/// java: World.rayTraceBlocks_do(LVec3D;LVec3D;Z)LMovingObjectPosition;
pub fn rayTraceBlocks_do(self: *World, from: Vec3D, to: Vec3D, liquids: bool) ?MovingObjectPosition {
    if (self.hooks) |h| return h.vtable.rayTraceBlocks_do(h.ptr, from, to, liquids);
    return self.func_28105_a(from, to, liquids, false);
}

// The check of one block along the ray, then the block's own trace.
fn traceBlock(self: *World, x: i32, y: i32, z: i32, from: Vec3D, to: Vec3D, liquids: bool, solid_only: bool) ?MovingObjectPosition {
    const id = self.getBlockId(x, y, z);
    const meta = self.getBlockMetadata(x, y, z);
    const block = Block.blocksList[@intCast(id)];
    if ((!solid_only or block == null or oop.virtual(Block, "getCollisionBoundingBoxFromPool", block.?, .{ self, x, y, z }) != null) and id > 0 and oop.virtual(Block, "canCollideCheck", block.?, .{ meta, liquids })) {
        return oop.virtual(Block, "collisionRayTrace", block.?, .{ self, x, y, z, from, to });
    }
    return null;
}

// Java moves the caller's `from` along the ray; here it is a copy.
/// java: World.func_28105_a(LVec3D;LVec3D;ZZ)LMovingObjectPosition;
pub fn func_28105_a(self: *World, from_in: Vec3D, to: Vec3D, liquids: bool, solid_only: bool) ?MovingObjectPosition {
    var from = from_in;
    const isNan = std.math.isNan;
    if (isNan(from.x_coord) or isNan(from.y_coord) or isNan(from.z_coord)) return null;
    if (isNan(to.x_coord) or isNan(to.y_coord) or isNan(to.z_coord)) return null;
    const end_x = MathHelper.floorDouble(to.x_coord);
    const end_y = MathHelper.floorDouble(to.y_coord);
    const end_z = MathHelper.floorDouble(to.z_coord);
    var x = MathHelper.floorDouble(from.x_coord);
    var y = MathHelper.floorDouble(from.y_coord);
    var z = MathHelper.floorDouble(from.z_coord);
    if (self.traceBlock(x, y, z, from, to, liquids, solid_only)) |hit| return hit;

    var steps: i32 = 200;
    while (steps >= 0) {
        steps -= 1;
        if (isNan(from.x_coord) or isNan(from.y_coord) or isNan(from.z_coord)) return null;
        if (x == end_x and y == end_y and z == end_z) return null;

        var move_x = true;
        var move_y = true;
        var move_z = true;
        var bound_x: f64 = 999.0;
        var bound_y: f64 = 999.0;
        var bound_z: f64 = 999.0;
        if (end_x > x) {
            bound_x = @as(f64, @floatFromInt(x)) + 1.0;
        } else if (end_x < x) {
            bound_x = @as(f64, @floatFromInt(x)) + 0.0;
        } else move_x = false;

        if (end_y > y) {
            bound_y = @as(f64, @floatFromInt(y)) + 1.0;
        } else if (end_y < y) {
            bound_y = @as(f64, @floatFromInt(y)) + 0.0;
        } else move_y = false;

        if (end_z > z) {
            bound_z = @as(f64, @floatFromInt(z)) + 1.0;
        } else if (end_z < z) {
            bound_z = @as(f64, @floatFromInt(z)) + 0.0;
        } else move_z = false;

        var t_x: f64 = 999.0;
        var t_y: f64 = 999.0;
        var t_z: f64 = 999.0;
        const dx = to.x_coord - from.x_coord;
        const dy = to.y_coord - from.y_coord;
        const dz = to.z_coord - from.z_coord;
        if (move_x) t_x = (bound_x - from.x_coord) / dx;
        if (move_y) t_y = (bound_y - from.y_coord) / dy;
        if (move_z) t_z = (bound_z - from.z_coord) / dz;

        var side: i32 = undefined;
        if (t_x < t_y and t_x < t_z) {
            side = if (end_x > x) 4 else 5;
            from.x_coord = bound_x;
            from.y_coord += dy * t_x;
            from.z_coord += dz * t_x;
        } else if (t_y < t_z) {
            side = if (end_y > y) 0 else 1;
            from.x_coord += dx * t_y;
            from.y_coord = bound_y;
            from.z_coord += dz * t_y;
        } else {
            side = if (end_z > z) 2 else 3;
            from.x_coord += dx * t_z;
            from.y_coord += dy * t_z;
            from.z_coord = bound_z;
        }

        x = MathHelper.floorDouble(from.x_coord);
        if (side == 5) x -%= 1;
        y = MathHelper.floorDouble(from.y_coord);
        if (side == 1) y -%= 1;
        z = MathHelper.floorDouble(from.z_coord);
        if (side == 3) z -%= 1;

        if (self.traceBlock(x, y, z, from, to, liquids, solid_only)) |hit| return hit;
    }

    return null;
}

/// java: World.playSoundAtEntity(LEntity;Ljava/lang/String;FF)V
pub fn playSoundAtEntity(self: *World, entity: *Entity, name: []const u8, volume: f32, pitch: f32) void {
    if (self.hooks) |h| return h.vtable.playSoundAtEntity(h.ptr, entity, name, volume, pitch);
    var i: usize = 0;
    while (i < self.world_accesses.items.len) : (i += 1) {
        self.world_accesses.items[i].playSound(name, entity.pos_x, entity.pos_y - @as(f64, entity.y_offset), entity.pos_z, volume, pitch);
    }
}

/// java: World.playSoundEffect(DDDLjava/lang/String;FF)V
pub fn playSoundEffect(self: *World, x: f64, y: f64, z: f64, name: []const u8, volume: f32, pitch: f32) void {
    if (self.hooks) |h| return h.vtable.playSoundEffect(h.ptr, x, y, z, name, volume, pitch);
    var i: usize = 0;
    while (i < self.world_accesses.items.len) : (i += 1) {
        self.world_accesses.items[i].playSound(name, x, y, z, volume, pitch);
    }
}

/// java: World.playRecord(Ljava/lang/String;III)V
pub fn playRecord(self: *World, name: ?[]const u8, x: i32, y: i32, z: i32) void {
    if (self.hooks) |h| return h.vtable.playRecord(h.ptr, name, x, y, z);
    var i: usize = 0;
    while (i < self.world_accesses.items.len) : (i += 1) {
        self.world_accesses.items[i].playRecord(name, x, y, z);
    }
}

/// java: World.spawnParticle(Ljava/lang/String;DDDDDD)V
pub fn spawnParticle(self: *World, name: []const u8, x: f64, y: f64, z: f64, dx: f64, dy: f64, dz: f64) void {
    if (self.hooks) |h| return h.vtable.spawnParticle(h.ptr, name, x, y, z, dx, dy, dz);
    var i: usize = 0;
    while (i < self.world_accesses.items.len) : (i += 1) {
        self.world_accesses.items[i].spawnParticle(name, x, y, z, dx, dy, dz);
    }
}

/// java: World.addWeatherEffect(LEntity;)Z
pub fn addWeatherEffect(self: *World, entity: *Entity) bool {
    self.weather_effects.append(self.gpa, entity) catch @panic("OOM");
    return true;
}

pub fn entityJoinedWorld(self: *World, entity: *Entity) bool {
    if (self.kind == .client) return oop.cast(WorldClient, self).entityJoinedWorld(entity);
    return self.superEntityJoinedWorld(entity);
}

/// java: World.entityJoinedWorld(LEntity;)Z
pub fn superEntityJoinedWorld(self: *World, entity: *Entity) bool {
    if (self.hooks) |h| return h.vtable.entityJoinedWorld(h.ptr, entity);
    const x = MathHelper.floorDouble(entity.pos_x / 16.0);
    const z = MathHelper.floorDouble(entity.pos_z / 16.0);
    var is_player = false;
    if (oop.instanceOf(EntityPlayer, entity)) is_player = true;

    if (!is_player and !self.chunkExists(x, z)) return false;
    if (oop.instanceOf(EntityPlayer, entity)) {
        self.player_entities.append(self.gpa, oop.cast(EntityPlayer, entity)) catch @panic("OOM");
        self.updateAllPlayersSleepingFlag();
    }

    oop.virtual(Chunk, "addEntity", self.getChunkFromChunkCoords(x, z), .{entity}) catch @panic("OOM");
    self.loaded_entity_list.append(self.gpa, entity) catch @panic("OOM");
    oop.virtual(World, "obtainEntitySkin", self, .{entity});
    return true;
}

/// java: World.obtainEntitySkin(LEntity;)V
pub fn obtainEntitySkin(self: *World, entity: *Entity) void {
    var i: usize = 0;
    while (i < self.world_accesses.items.len) : (i += 1) {
        self.world_accesses.items[i].obtainEntitySkin(entity);
    }
}

/// java: World.releaseEntitySkin(LEntity;)V
pub fn releaseEntitySkin(self: *World, entity: *Entity) void {
    var i: usize = 0;
    while (i < self.world_accesses.items.len) : (i += 1) {
        self.world_accesses.items[i].releaseEntitySkin(entity);
    }
}

// `ArrayList.remove(Object)`: the first equal element, and Entity.equals compares ids.
fn removeEntityById(list: *std.ArrayList(*Entity), entity: *const Entity) void {
    for (list.items, 0..) |other, i| {
        if (entity.entity_id == other.entity_id) {
            _ = list.orderedRemove(i);
            return;
        }
    }
}

fn removePlayerEntity(self: *World, player: *EntityPlayer) void {
    const id = oop.cast(Entity, player).entity_id;
    for (self.player_entities.items, 0..) |other, i| {
        if (oop.cast(Entity, other).entity_id == id) {
            _ = self.player_entities.orderedRemove(i);
            return;
        }
    }
}

pub fn setEntityDead(self: *World, entity: *Entity) void {
    if (self.kind == .client) return oop.cast(WorldClient, self).setEntityDead(entity);
    self.superSetEntityDead(entity);
}

/// java: World.setEntityDead(LEntity;)V
pub fn superSetEntityDead(self: *World, entity: *Entity) void {
    if (entity.riddenByEntity()) |rider| oop.virtual(Entity, "mountEntity", rider, .{null});
    if (entity.ridingEntity() != null) oop.virtual(Entity, "mountEntity", entity, .{null});

    oop.virtual(Entity, "setEntityDead", entity, .{});
    if (oop.instanceOf(EntityPlayer, entity)) {
        self.removePlayerEntity(oop.cast(EntityPlayer, entity));
        self.updateAllPlayersSleepingFlag();
    }
}

/// java: World.removePlayer(LEntity;)V (server only)
pub fn removePlayer(self: *World, entity: *Entity) void {
    oop.virtual(Entity, "setEntityDead", entity, .{});
    if (oop.instanceOf(EntityPlayer, entity)) {
        self.removePlayerEntity(oop.cast(EntityPlayer, entity));
        self.updateAllPlayersSleepingFlag();
    }

    self.removeFromChunk(entity);
    removeEntityById(&self.loaded_entity_list, entity);
    oop.virtual(World, "releaseEntitySkin", self, .{entity});
}

// Takes an entity out of the chunk it is listed in, if that is loaded.
fn removeFromChunk(self: *World, entity: *Entity) void {
    const x = entity.chunk_coord_x;
    const z = entity.chunk_coord_z;
    if (entity.added_to_chunk and self.chunkExists(x, z)) {
        oop.virtual(Chunk, "removeEntity", self.getChunkFromChunkCoords(x, z), .{entity});
    }
}

/// java: World.addWorldAccess(LIWorldAccess;)V
pub fn addWorldAccess(self: *World, access: IWorldAccess) void {
    self.world_accesses.append(self.gpa, access) catch @panic("OOM");
}

/// java: World.removeWorldAccess(LIWorldAccess;)V (client only)
pub fn removeWorldAccess(self: *World, access: IWorldAccess) void {
    for (self.world_accesses.items, 0..) |other, i| {
        if (other.ptr == access.ptr) {
            _ = self.world_accesses.orderedRemove(i);
            return;
        }
    }
}

/// java: World.getCollidingBoundingBoxes(LEntity;LAxisAlignedBB;)Ljava/util/List;
pub fn getCollidingBoundingBoxes(self: *World, entity: *Entity, box: *AxisAlignedBB) []const *AxisAlignedBB {
    self.colliding_bounding_boxes.clearRetainingCapacity();
    const r: Range = .of(box);

    var x = r.x0;
    while (x < r.x1) : (x +%= 1) {
        var z = r.z0;
        while (z < r.z1) : (z +%= 1) {
            if (self.blockExists(x, 64, z)) {
                var y = r.y0 -% 1;
                while (y < r.y1) : (y +%= 1) {
                    if (Block.blocksList[@intCast(self.getBlockId(x, y, z))]) |block| {
                        oop.virtual(Block, "getCollidingBoundingBoxes", block, .{ self.gpa, self, x, y, z, box, &self.colliding_bounding_boxes });
                    }
                }
            }
        }
    }

    const grow: f64 = 0.25;
    const near = self.getEntitiesWithinAABBExcludingEntity(entity, box.expand(grow, grow, grow));

    for (near) |other| {
        var found = oop.virtual(Entity, "getBoundingBox", other, .{});
        if (found != null and found.?.intersectsWith(box)) {
            self.colliding_bounding_boxes.append(self.gpa, found.?) catch @panic("OOM");
        }

        found = oop.virtual(Entity, "getCollisionBox", entity, .{other});
        if (found != null and found.?.intersectsWith(box)) {
            self.colliding_bounding_boxes.append(self.gpa, found.?) catch @panic("OOM");
        }
    }

    return self.colliding_bounding_boxes.items;
}

// `MathHelper.cos(angle * (float)Math.PI * 2.0F) * 2.0F`
fn dayCos(angle: f32) f32 {
    const pi: f32 = @floatCast(@as(f64, std.math.pi));
    return MathHelper.cos(angle * pi * 2.0) * 2.0;
}

fn clamp01(value: f32) f32 {
    var v = value;
    if (v < 0.0) v = 0.0;
    if (v > 1.0) v = 1.0;
    return v;
}

/// java: World.calculateSkylightSubtracted(F)I
pub fn calculateSkylightSubtracted(self: *World, partial: f32) i32 {
    const angle = self.getCelestialAngle(partial);
    var light: f32 = 1.0 - (dayCos(angle) + 0.5);
    light = clamp01(light);

    light = 1.0 - light;
    light = @floatCast(@as(f64, light) * (1.0 - @as(f64, self.func_27162_g(partial) * 5.0) / 16.0));
    light = @floatCast(@as(f64, light) * (1.0 - @as(f64, self.func_27166_f(partial) * 5.0) / 16.0));
    light = 1.0 - light;
    return int.f2i(light * 11.0);
}

/// java: World.func_4079_a(LEntity;F)LVec3D; (client only)
pub fn func_4079_a(self: *World, entity: *Entity, partial: f32) Vec3D {
    const angle = self.getCelestialAngle(partial);
    const day = clamp01(dayCos(angle) + 0.5);

    const x = MathHelper.floorDouble(entity.pos_x);
    const z = MathHelper.floorDouble(entity.pos_z);
    const temperature: f32 = @floatCast(oop.virtual(WorldChunkManager, "getTemperature", self.getWorldChunkManager(), .{ x, z }));
    const color = oop.virtual(WorldChunkManager, "getBiomeGenAt", self.getWorldChunkManager(), .{ x, z }).getSkyColorByTemp(temperature);
    var r = @as(f32, @floatFromInt((color >> 16) & 255)) / 255.0;
    var g = @as(f32, @floatFromInt((color >> 8) & 255)) / 255.0;
    var b = @as(f32, @floatFromInt(color & 255)) / 255.0;
    r *= day;
    g *= day;
    b *= day;
    const rain = self.func_27162_g(partial);
    if (rain > 0.0) {
        const gray = (r * 0.3 + g * 0.59 + b * 0.11) * 0.6;
        const keep = 1.0 - rain * @as(f32, 12.0 / 16.0);
        r = r * keep + gray * (1.0 - keep);
        g = g * keep + gray * (1.0 - keep);
        b = b * keep + gray * (1.0 - keep);
    }

    const thunder = self.func_27166_f(partial);
    if (thunder > 0.0) {
        const gray = (r * 0.3 + g * 0.59 + b * 0.11) * 0.2;
        const keep = 1.0 - thunder * @as(f32, 12.0 / 16.0);
        r = r * keep + gray * (1.0 - keep);
        g = g * keep + gray * (1.0 - keep);
        b = b * keep + gray * (1.0 - keep);
    }

    if (self.field_27172_i > 0) {
        var flash = @as(f32, @floatFromInt(self.field_27172_i)) - partial;
        if (flash > 1.0) flash = 1.0;

        flash *= 0.45;
        r = r * (1.0 - flash) + @as(f32, 0.8) * flash;
        g = g * (1.0 - flash) + @as(f32, 0.8) * flash;
        b = b * (1.0 - flash) + @as(f32, 1.0) * flash;
    }

    return .createVector(r, g, b);
}

/// java: World.getCelestialAngle(F)F
pub fn getCelestialAngle(self: *World, partial: f32) f32 {
    return oop.virtual(WorldProvider, "calculateCelestialAngle", self.worldProvider(), .{ self.worldInfo().getWorldTime(), partial });
}

/// java: World.func_628_d(F)LVec3D; (client only)
pub fn func_628_d(self: *World, partial: f32) Vec3D {
    const angle = self.getCelestialAngle(partial);
    const day = clamp01(dayCos(angle) + 0.5);

    var r = @as(f32, @floatFromInt((self.field_1019_f >> 16) & 255)) / 255.0;
    var g = @as(f32, @floatFromInt((self.field_1019_f >> 8) & 255)) / 255.0;
    var b = @as(f32, @floatFromInt(self.field_1019_f & 255)) / 255.0;
    const rain = self.func_27162_g(partial);
    if (rain > 0.0) {
        const gray = (r * 0.3 + g * 0.59 + b * 0.11) * 0.6;
        const keep = 1.0 - rain * 0.95;
        r = r * keep + gray * (1.0 - keep);
        g = g * keep + gray * (1.0 - keep);
        b = b * keep + gray * (1.0 - keep);
    }

    r *= day * 0.9 + 0.1;
    g *= day * 0.9 + 0.1;
    b *= day * 0.85 + 0.15;
    const thunder = self.func_27166_f(partial);
    if (thunder > 0.0) {
        const gray = (r * 0.3 + g * 0.59 + b * 0.11) * 0.2;
        const keep = 1.0 - thunder * 0.95;
        r = r * keep + gray * (1.0 - keep);
        g = g * keep + gray * (1.0 - keep);
        b = b * keep + gray * (1.0 - keep);
    }

    return .createVector(r, g, b);
}

/// java: World.getFogColor(F)LVec3D; (client only)
pub fn getFogColor(self: *World, partial: f32) Vec3D {
    const angle = self.getCelestialAngle(partial);
    return oop.virtual(WorldProvider, "func_4096_a", self.worldProvider(), .{ angle, partial });
}

// The server's own findTopSolidBlock skips liquids; its getTopSolidOrLiquidBlock is the client's
// findTopSolidBlock, so callers shared by both sides use `getTopSolidOrLiquidBlock`.
/// java: World.findTopSolidBlock(II)I
pub fn findTopSolidBlock(self: *World, x: i32, z: i32) i32 {
    if (client) return self.getTopSolidOrLiquidBlock(x, z);
    const chunk = self.getChunkFromBlockCoords(x, z);
    var y: i32 = 127;
    while (y > 0) : (y -= 1) {
        const id = oop.virtual(Chunk, "getBlockID", chunk, .{ x & 15, y, z & 15 });
        if (id != 0 and oop.virtual(Material, "getIsSolid", Block.blocksList[@intCast(id)].?.block_material, .{})) return y + 1;
    }
    return -1;
}

/// java: World.getTopSolidOrLiquidBlock(II)I (server only)
pub fn getTopSolidOrLiquidBlock(self: *World, x: i32, z: i32) i32 {
    if (self.hooks) |h| return h.vtable.findTopSolidBlock(h.ptr, x, z);
    const chunk = self.getChunkFromBlockCoords(x, z);
    var y: i32 = 127;
    while (y > 0) : (y -= 1) {
        const id = oop.virtual(Chunk, "getBlockID", chunk, .{ x & 15, y, z & 15 });
        const material = if (id == 0) Material.air else Block.blocksList[@intCast(id)].?.block_material;
        if (oop.virtual(Material, "getIsSolid", material, .{}) or oop.virtual(Material, "getIsLiquid", material, .{})) return y + 1;
    }
    return -1;
}

/// java: World.getStarBrightness(F)F (client only)
pub fn getStarBrightness(self: *World, partial: f32) f32 {
    const angle = self.getCelestialAngle(partial);
    const v = clamp01(1.0 - (dayCos(angle) + @as(f32, 12.0 / 16.0)));
    return v * v * 0.5;
}

pub fn scheduleBlockUpdate(self: *World, x: i32, y: i32, z: i32, id: i32, delay: i32) void {
    if (self.kind == .client) return oop.cast(WorldClient, self).scheduleBlockUpdate(x, y, z, id, delay);
    self.superScheduleBlockUpdate(x, y, z, id, delay);
}

/// java: World.scheduleBlockUpdate(IIIII)V
pub fn superScheduleBlockUpdate(self: *World, x: i32, y: i32, z: i32, id: i32, delay: i32) void {
    if (self.hooks) |h| return h.vtable.scheduleBlockUpdate(h.ptr, x, y, z, id, delay);
    var entry = NextTickListEntry.init(x, y, z, id);
    const range: i32 = 8;
    if (self.scheduled_updates_are_immediate) {
        self.runTick(&entry);
    } else if (self.checkChunksExist(x -% range, y -% range, z -% range, x +% range, y +% range, z +% range)) {
        if (id > 0) {
            _ = entry.setScheduledTime(@as(i64, delay) +% self.worldInfo().getWorldTime());
        }

        if (!self.scheduled_tick_set.contains(&entry)) {
            const owned = self.gpa.create(NextTickListEntry) catch @panic("OOM");
            owned.* = entry;
            _ = self.scheduled_tick_set.add(self.gpa, owned) catch @panic("OOM");
            var at = self.scheduled_tick_tree_set.items.len;
            while (at > 0 and self.scheduled_tick_tree_set.items[at - 1].comparer(owned.*) < 0) at -= 1;
            self.scheduled_tick_tree_set.insert(self.gpa, at, owned) catch @panic("OOM");
        }
    }
}

// What an immediate update and a due one both do with their entry.
fn runTick(self: *World, entry: *const NextTickListEntry) void {
    const range: i32 = 8;
    const x = entry.x_coord;
    const y = entry.y_coord;
    const z = entry.z_coord;
    if (self.checkChunksExist(x -% range, y -% range, z -% range, x +% range, y +% range, z +% range)) {
        const id = self.getBlockId(x, y, z);
        if (id == entry.block_id and id > 0) {
            oop.virtual(Block, "updateTick", Block.blocksList[@intCast(id)].?, .{ self, x, y, z, &self.rand });
        }
    }
}

/// java: World.updateEntities()V
pub fn updateEntities(self: *World) void {
    var i: usize = 0;
    while (i < self.weather_effects.items.len) {
        const entity = self.weather_effects.items[i];
        oop.virtual(Entity, "onUpdate", entity, .{});
        if (entity.is_dead) {
            _ = self.weather_effects.orderedRemove(i);
        } else i += 1;
    }

    self.removeUnloaded();

    i = 0;
    while (i < self.loaded_entity_list.items.len) {
        const entity = self.loaded_entity_list.items[i];
        if (entity.ridingEntity()) |mount| {
            if (!mount.is_dead and mount.riddenByEntity() == entity) {
                i += 1;
                continue;
            }

            mount.ridden_by_entity = null;
            entity.riding_entity = null;
        }

        if (!entity.is_dead) self.updateEntity(entity);

        if (entity.is_dead) {
            self.removeFromChunk(entity);
            _ = self.loaded_entity_list.orderedRemove(i);
            oop.virtual(World, "releaseEntitySkin", self, .{entity});
        } else i += 1;
    }

    self.field_31055_l = true;
    var t: usize = 0;
    while (t < self.loaded_tile_entity_list.items.len) {
        const tile = self.loaded_tile_entity_list.items[t];
        if (!tile.func_31006_g()) oop.virtual(TileEntity, "updateEntity", tile, .{});

        if (tile.func_31006_g()) {
            _ = self.loaded_tile_entity_list.orderedRemove(t);
            const chunk = self.getChunkFromChunkCoords(tile.x_coord >> 4, tile.z_coord >> 4);
            oop.virtual(Chunk, "removeChunkBlockTileEntity", chunk, .{ tile.x_coord & 15, tile.y_coord, tile.z_coord & 15 });
        } else t += 1;
    }

    self.field_31055_l = false;
    if (self.field_30900_e.items.len != 0) {
        var p: usize = 0;
        while (p < self.field_30900_e.items.len) : (p += 1) {
            const tile = self.field_30900_e.items[p];
            if (!tile.func_31006_g()) {
                if (std.mem.findScalar(*TileEntity, self.loaded_tile_entity_list.items, tile) == null) {
                    self.loaded_tile_entity_list.append(self.gpa, tile) catch @panic("OOM");
                }

                const chunk = self.getChunkFromChunkCoords(tile.x_coord >> 4, tile.z_coord >> 4);
                oop.virtual(Chunk, "setChunkBlockTileEntity", chunk, .{ tile.x_coord & 15, tile.y_coord, tile.z_coord & 15, tile }) catch @panic("OOM");

                self.markBlockNeedsUpdate(tile.x_coord, tile.y_coord, tile.z_coord);
            }
        }

        self.field_30900_e.clearRetainingCapacity();
    }
}

// The head of updateEntities and updateEntityList: the unloaded entities leave.
fn removeUnloaded(self: *World) void {
    var kept: usize = 0;
    for (self.loaded_entity_list.items) |entity| {
        for (self.unloaded_entity_list.items) |gone| {
            if (gone.entity_id == entity.entity_id) break;
        } else {
            self.loaded_entity_list.items[kept] = entity;
            kept += 1;
        }
    }
    self.loaded_entity_list.shrinkRetainingCapacity(kept);

    var i: usize = 0;
    while (i < self.unloaded_entity_list.items.len) : (i += 1) self.removeFromChunk(self.unloaded_entity_list.items[i]);

    i = 0;
    while (i < self.unloaded_entity_list.items.len) : (i += 1) {
        oop.virtual(World, "releaseEntitySkin", self, .{self.unloaded_entity_list.items[i]});
    }

    self.unloaded_entity_list.clearRetainingCapacity();
}

/// java: World.func_31054_a(Ljava/util/Collection;)V
pub fn func_31054_a(self: *World, tiles: []const *TileEntity) void {
    if (self.chunk_hooks) |h| return h.vtable.func_31054_a(h.ptr, tiles);
    const list = if (self.field_31055_l) &self.field_30900_e else &self.loaded_tile_entity_list;
    list.appendSlice(self.gpa, tiles) catch @panic("OOM");
}

/// java: World.updateEntity(LEntity;)V
pub fn updateEntity(self: *World, entity: *Entity) void {
    oop.virtual(World, "updateEntityWithOptionalForce", self, .{ entity, true });
}

/// java: World.updateEntityWithOptionalForce(LEntity;Z)V
pub fn updateEntityWithOptionalForce(self: *World, entity: *Entity, force: bool) void {
    const x = MathHelper.floorDouble(entity.pos_x);
    const z = MathHelper.floorDouble(entity.pos_z);
    const range: i32 = 32;
    if (force and !self.checkChunksExist(x -% range, 0, z -% range, x +% range, 128, z +% range)) return;

    entity.last_tick_pos_x = entity.pos_x;
    entity.last_tick_pos_y = entity.pos_y;
    entity.last_tick_pos_z = entity.pos_z;
    entity.prev_rotation_yaw = entity.rotation_yaw;
    entity.prev_rotation_pitch = entity.rotation_pitch;
    if (force and entity.added_to_chunk) {
        if (entity.ridingEntity() != null) {
            oop.virtual(Entity, "updateRidden", entity, .{});
        } else {
            oop.virtual(Entity, "onUpdate", entity, .{});
        }
    }

    if (!std.math.isFinite(entity.pos_x)) entity.pos_x = entity.last_tick_pos_x;
    if (!std.math.isFinite(entity.pos_y)) entity.pos_y = entity.last_tick_pos_y;
    if (!std.math.isFinite(entity.pos_z)) entity.pos_z = entity.last_tick_pos_z;
    if (!std.math.isFinite(entity.rotation_pitch)) entity.rotation_pitch = entity.prev_rotation_pitch;
    if (!std.math.isFinite(entity.rotation_yaw)) entity.rotation_yaw = entity.prev_rotation_yaw;

    const chunk_x = MathHelper.floorDouble(entity.pos_x / 16.0);
    const chunk_y = MathHelper.floorDouble(entity.pos_y / 16.0);
    const chunk_z = MathHelper.floorDouble(entity.pos_z / 16.0);
    if (!entity.added_to_chunk or entity.chunk_coord_x != chunk_x or entity.chunk_coord_y != chunk_y or entity.chunk_coord_z != chunk_z) {
        if (entity.added_to_chunk and self.chunkExists(entity.chunk_coord_x, entity.chunk_coord_z)) {
            const chunk = self.getChunkFromChunkCoords(entity.chunk_coord_x, entity.chunk_coord_z);
            oop.virtual(Chunk, "removeEntityAtIndex", chunk, .{ entity, entity.chunk_coord_y });
        }

        if (self.chunkExists(chunk_x, chunk_z)) {
            entity.added_to_chunk = true;
            oop.virtual(Chunk, "addEntity", self.getChunkFromChunkCoords(chunk_x, chunk_z), .{entity}) catch @panic("OOM");
        } else {
            entity.added_to_chunk = false;
        }
    }

    if (force and entity.added_to_chunk) {
        if (entity.riddenByEntity()) |rider| {
            if (!rider.is_dead and rider.ridingEntity() == entity) {
                self.updateEntity(rider);
            } else {
                rider.riding_entity = null;
                entity.ridden_by_entity = null;
            }
        }
    }
}

/// java: World.checkIfAABBIsClear(LAxisAlignedBB;)Z
pub fn checkIfAABBIsClear(self: *World, box: *AxisAlignedBB) bool {
    for (self.getEntitiesWithinAABBExcludingEntity(null, box)) |entity| {
        if (!entity.is_dead and entity.prevent_entity_spawning) return false;
    }
    return true;
}

// The block ranges the box scans share.
const Range = struct {
    x0: i32,
    x1: i32,
    y0: i32,
    y1: i32,
    z0: i32,
    z1: i32,

    fn of(box: *const AxisAlignedBB) Range {
        return .{
            .x0 = MathHelper.floorDouble(box.min_x),
            .x1 = MathHelper.floorDouble(box.max_x + 1.0),
            .y0 = MathHelper.floorDouble(box.min_y),
            .y1 = MathHelper.floorDouble(box.max_y + 1.0),
            .z0 = MathHelper.floorDouble(box.min_z),
            .z1 = MathHelper.floorDouble(box.max_z + 1.0),
        };
    }
};

// getIsAnyLiquid and func_27069_b: any block in range, or any liquid one.
fn anyBlockIn(self: *World, box: *const AxisAlignedBB, liquid_only: bool) bool {
    var r: Range = .of(box);
    // Java's correction for the truncation of negative coordinates.
    if (box.min_x < 0.0) r.x0 -%= 1;
    if (box.min_y < 0.0) r.y0 -%= 1;
    if (box.min_z < 0.0) r.z0 -%= 1;

    var x = r.x0;
    while (x < r.x1) : (x +%= 1) {
        var y = r.y0;
        while (y < r.y1) : (y +%= 1) {
            var z = r.z0;
            while (z < r.z1) : (z +%= 1) {
                if (Block.blocksList[@intCast(self.getBlockId(x, y, z))]) |block| {
                    if (!liquid_only or oop.virtual(Material, "getIsLiquid", block.block_material, .{})) return true;
                }
            }
        }
    }
    return false;
}

/// java: World.getIsAnyLiquid(LAxisAlignedBB;)Z
pub fn getIsAnyLiquid(self: *World, box: *const AxisAlignedBB) bool {
    return self.anyBlockIn(box, true);
}

/// java: World.func_27069_b(LAxisAlignedBB;)Z (server only)
pub fn func_27069_b(self: *World, box: *const AxisAlignedBB) bool {
    return self.anyBlockIn(box, false);
}

/// java: World.isBoundingBoxBurning(LAxisAlignedBB;)Z
pub fn isBoundingBoxBurning(self: *World, box: *const AxisAlignedBB) bool {
    const r: Range = .of(box);
    if (self.checkChunksExist(r.x0, r.y0, r.z0, r.x1, r.y1, r.z1)) {
        var x = r.x0;
        while (x < r.x1) : (x +%= 1) {
            var y = r.y0;
            while (y < r.y1) : (y +%= 1) {
                var z = r.z0;
                while (z < r.z1) : (z +%= 1) {
                    const id = self.getBlockId(x, y, z);
                    if (id == Blocks.id.fire or id == Blocks.id.lavaMoving or id == Blocks.id.lavaStill) return true;
                }
            }
        }
    }
    return false;
}

/// java: World.handleMaterialAcceleration(LAxisAlignedBB;LMaterial;LEntity;)Z
pub fn handleMaterialAcceleration(self: *World, box: *const AxisAlignedBB, material: *Material, entity: *Entity) bool {
    const r: Range = .of(box);
    if (!self.checkChunksExist(r.x0, r.y0, r.z0, r.x1, r.y1, r.z1)) return false;
    var found = false;
    var push: Vec3D = .createVector(0.0, 0.0, 0.0);

    var x = r.x0;
    while (x < r.x1) : (x +%= 1) {
        var y = r.y0;
        while (y < r.y1) : (y +%= 1) {
            var z = r.z0;
            while (z < r.z1) : (z +%= 1) {
                if (Block.blocksList[@intCast(self.getBlockId(x, y, z))]) |block| {
                    if (block.block_material == material) {
                        const surface: f64 = @as(f32, @floatFromInt(y +% 1)) - BlockFluid.getPercentAir(self.getBlockMetadata(x, y, z));
                        if (@as(f64, @floatFromInt(r.y1)) >= surface) {
                            found = true;
                            oop.virtual(Block, "velocityToAddToEntity", block, .{ self, x, y, z, entity, &push });
                        }
                    }
                }
            }
        }
    }

    if (push.lengthVector() > 0.0) {
        push = push.normalize();
        const strength: f64 = 0.014;
        entity.motion_x += push.x_coord * strength;
        entity.motion_y += push.y_coord * strength;
        entity.motion_z += push.z_coord * strength;
    }

    return found;
}

/// java: World.isMaterialInBB(LAxisAlignedBB;LMaterial;)Z
pub fn isMaterialInBB(self: *World, box: *const AxisAlignedBB, material: *Material) bool {
    const r: Range = .of(box);
    var x = r.x0;
    while (x < r.x1) : (x +%= 1) {
        var y = r.y0;
        while (y < r.y1) : (y +%= 1) {
            var z = r.z0;
            while (z < r.z1) : (z +%= 1) {
                if (Block.blocksList[@intCast(self.getBlockId(x, y, z))]) |block| {
                    if (block.block_material == material) return true;
                }
            }
        }
    }
    return false;
}

/// java: World.isAABBInMaterial(LAxisAlignedBB;LMaterial;)Z
pub fn isAABBInMaterial(self: *World, box: *const AxisAlignedBB, material: *Material) bool {
    const r: Range = .of(box);
    var x = r.x0;
    while (x < r.x1) : (x +%= 1) {
        var y = r.y0;
        while (y < r.y1) : (y +%= 1) {
            var z = r.z0;
            while (z < r.z1) : (z +%= 1) {
                if (Block.blocksList[@intCast(self.getBlockId(x, y, z))]) |block| {
                    if (block.block_material == material) {
                        const meta = self.getBlockMetadata(x, y, z);
                        var surface: f64 = @floatFromInt(y +% 1);
                        if (meta < 8) {
                            surface = @as(f64, @floatFromInt(y +% 1)) - @as(f64, @floatFromInt(meta)) / 8.0;
                        }
                        if (surface >= box.min_y) return true;
                    }
                }
            }
        }
    }
    return false;
}

/// java: World.createExplosion(LEntity;DDDF)LExplosion;
pub fn createExplosion(self: *World, exploder: ?*Entity, x: f64, y: f64, z: f64, size: f32) void {
    oop.virtual(World, "newExplosion", self, .{ exploder, x, y, z, size, false });
}

/// java: World.newExplosion(LEntity;DDDFZ)LExplosion;
pub fn newExplosion(self: *World, exploder: ?*Entity, x: f64, y: f64, z: f64, size: f32, flaming: bool) void {
    if (self.explosion_hook) |hook| return hook(self, exploder, x, y, z, size, flaming);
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
                if (self.rayTraceBlocks(.createVector(x, y, z), target) == null) clear +%= 1;
                total +%= 1;
            }
        }
    }
    return @as(f32, @floatFromInt(clear)) / @as(f32, @floatFromInt(total));
}

/// java: World.onBlockHit(LEntityPlayer;IIII)V
pub fn onBlockHit(self: *World, player: ?*EntityPlayer, x_in: i32, y_in: i32, z_in: i32, face: i32) void {
    var x = x_in;
    var y = y_in;
    var z = z_in;
    if (face == 0) y -%= 1;
    if (face == 1) y +%= 1;
    if (face == 2) z -%= 1;
    if (face == 3) z +%= 1;
    if (face == 4) x -%= 1;
    if (face == 5) x +%= 1;

    if (self.getBlockId(x, y, z) == Blocks.id.fire) {
        self.playAuxSFXFrom(player, 1004, x, y, z, 0);
        _ = self.setBlockWithNotify(x, y, z, 0);
    }
}

/// java: World.func_4085_a(Ljava/lang/Class;)LEntity; (client only)
pub fn func_4085_a(_: *World, comptime T: type) ?*T {
    return null;
}

// The caller frees the string.
/// java: World.func_687_d()Ljava/lang/String; (client only)
pub fn func_687_d(self: *World, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    return std.fmt.allocPrint(gpa, "All: {d}", .{self.loaded_entity_list.items.len});
}

/// java: World.func_21119_g()Ljava/lang/String; (client only)
pub fn func_21119_g(self: *World) []const u8 {
    return self.chunk_provider.?.makeString();
}

/// java: World.getBlockTileEntity(III)LTileEntity;
pub fn getBlockTileEntity(self: *World, x: i32, y: i32, z: i32) ?*TileEntity {
    if (self.hooks) |h| return h.vtable.getBlockTileEntity(h.ptr, x, y, z);
    const chunk = self.getChunkFromChunkCoords(x >> 4, z >> 4);
    return oop.virtual(Chunk, "getChunkBlockTileEntity", chunk, .{ x & 15, y, z & 15 });
}

/// java: World.setBlockTileEntity(IIILTileEntity;)V
pub fn setBlockTileEntity(self: *World, x: i32, y: i32, z: i32, tile_in: ?*TileEntity) void {
    if (self.chunk_hooks) |h| return h.vtable.setBlockTileEntity(h.ptr, x, y, z, tile_in);
    const tile = tile_in.?;
    if (!tile.func_31006_g()) {
        if (self.field_31055_l) {
            tile.x_coord = x;
            tile.y_coord = y;
            tile.z_coord = z;
            self.field_30900_e.append(self.gpa, tile) catch @panic("OOM");
        } else {
            self.addLoadedTileEntity(tile);
            const chunk = self.getChunkFromChunkCoords(x >> 4, z >> 4);
            oop.virtual(Chunk, "setChunkBlockTileEntity", chunk, .{ x & 15, y, z & 15, tile }) catch @panic("OOM");
        }
    }
}

// `loadedTileEntityList.add`.
pub fn addLoadedTileEntity(self: *World, tile: *TileEntity) void {
    if (self.chunk_hooks) |h| return h.vtable.addLoadedTileEntity(h.ptr, tile);
    self.loaded_tile_entity_list.append(self.gpa, tile) catch @panic("OOM");
}

/// java: World.removeBlockTileEntity(III)V
pub fn removeBlockTileEntity(self: *World, x: i32, y: i32, z: i32) void {
    if (self.chunk_hooks) |h| return h.vtable.removeBlockTileEntity(h.ptr, x, y, z);
    const found = self.getBlockTileEntity(x, y, z);
    if (found != null and self.field_31055_l) {
        found.?.func_31005_i();
    } else {
        if (found) |tile| {
            if (std.mem.findScalar(*TileEntity, self.loaded_tile_entity_list.items, tile)) |at| _ = self.loaded_tile_entity_list.orderedRemove(at);
        }

        const chunk = self.getChunkFromChunkCoords(x >> 4, z >> 4);
        oop.virtual(Chunk, "removeChunkBlockTileEntity", chunk, .{ x & 15, y, z & 15 });
    }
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

/// java: World.saveWorldIndirectly(LIProgressUpdate;)V (client only)
pub fn saveWorldIndirectly(self: *World, progress: ?IProgressUpdate) anyerror!void {
    try self.saveWorld(true, progress);
}

/// java: World.updatingLighting()Z
pub fn updatingLighting(self: *World) bool {
    if (self.lighting_updates_counter >= 50) return false;
    self.lighting_updates_counter += 1;
    defer self.lighting_updates_counter -= 1;

    var budget: i32 = 500;
    while (self.lighting_to_update.items.len > 0) {
        budget -= 1;
        if (budget <= 0) return true;

        var next = self.lighting_to_update.pop().?;
        next.updateLight(self);
    }

    return false;
}

/// java: World.scheduleLightingUpdate(LEnumSkyBlock;IIIIII)V
pub fn scheduleLightingUpdate(self: *World, kind: EnumSkyBlock, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32) void {
    if (self.chunk_hooks) |h| return h.vtable.scheduleLightingUpdate(h.ptr, kind, x0, y0, z0, x1, y1, z1);
    self.scheduleLightingUpdate_do(kind, x0, y0, z0, x1, y1, z1, true);
}

/// java: World.scheduleLightingUpdate_do(LEnumSkyBlock;IIIIIIZ)V
pub fn scheduleLightingUpdate_do(self: *World, kind: EnumSkyBlock, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32, merge: bool) void {
    if (self.worldProvider().has_no_sky and kind == .sky) return;
    lighting_updates_scheduled +%= 1;
    defer lighting_updates_scheduled -%= 1;
    if (lighting_updates_scheduled == 50) return;

    const x = int.idiv(x1 +% x0, 2);
    const z = int.idiv(z1 +% z0, 2);
    if (!self.blockExists(x, 64, z)) return;
    if (oop.virtual(Chunk, "isEmpty", self.getChunkFromBlockCoords(x, z), .{})) return;

    const count = self.lighting_to_update.items.len;
    if (merge) {
        for (0..@min(5, count)) |i| {
            const pending = &self.lighting_to_update.items[self.lighting_to_update.items.len - i - 1];
            if (pending.sky_block == kind and pending.expand(x0, y0, z0, x1, y1, z1)) return;
        }
    }

    self.lighting_to_update.append(self.gpa, .init(kind, x0, y0, z0, x1, y1, z1)) catch @panic("OOM");
    const limit: i32 = 1000000;
    if (self.lighting_to_update.items.len > 1000000) {
        std.debug.print("More than {d} updates, aborting lighting updates\n", .{limit});
        self.lighting_to_update.clearRetainingCapacity();
    }
}

/// java: World.calculateInitialSkylight()V
pub fn calculateInitialSkylight(self: *World) void {
    const subtracted = self.calculateSkylightSubtracted(1.0);
    if (subtracted != self.skylight_subtracted) self.skylight_subtracted = subtracted;
}

/// java: World.setAllowedMobSpawns(ZZ)V
pub fn setAllowedMobSpawns(self: *World, hostile: bool, peaceful: bool) void {
    self.spawn_hostile_mobs = hostile;
    self.spawn_peaceful_mobs = peaceful;
}

pub fn tick(self: *World) anyerror!void {
    if (self.kind == .client) return oop.cast(WorldClient, self).tick();
    return self.superTick();
}

/// java: World.tick()V
pub fn superTick(self: *World) anyerror!void {
    oop.virtual(World, "updateWeather", self, .{});
    if (self.isAllPlayersFullyAsleep()) {
        var woken = false;
        if (self.spawn_hostile_mobs and self.difficulty_setting >= 1) {
            woken = SpawnerAnimals.performSleepSpawning(self, self.player_entities.items);
        }

        if (!woken) {
            const next = self.worldInfo().getWorldTime() +% 24000;
            self.worldInfo().setWorldTime(next -% int.lrem(next, 24000));
            self.wakeUpAllPlayers();
        }
    }

    _ = try SpawnerAnimals.performSpawning(self.gpa, self, self.spawn_hostile_mobs, self.spawn_peaceful_mobs);
    _ = try self.chunk_provider.?.unload100OldestChunks();
    const subtracted = self.calculateSkylightSubtracted(1.0);
    if (subtracted != self.skylight_subtracted) {
        self.skylight_subtracted = subtracted;

        var i: usize = 0;
        while (i < self.world_accesses.items.len) : (i += 1) self.world_accesses.items[i].updateAllRenderers();
    }

    const time = self.worldInfo().getWorldTime() +% 1;
    if (int.lrem(time, self.autosave_period) == 0) try self.saveWorld(false, null);

    self.worldInfo().setWorldTime(time);
    _ = oop.virtual(World, "TickUpdates", self, .{false});
    oop.virtual(World, "updateBlocksAndPlayCaveSounds", self, .{});
}

/// java: World.func_27163_E()V
fn func_27163_E(self: *World) void {
    if (self.worldInfo().getRaining()) {
        self.raining_strength = 1.0;
        if (self.worldInfo().getThundering()) self.thundering_strength = 1.0;
    }
}

// The strength moves by 0.01 towards its state and stays within [0, 1].
pub fn stepStrength(strength: f32, on: bool) f32 {
    const next: f32 = @floatCast(if (on) @as(f64, strength) + 0.01 else @as(f64, strength) - 0.01);
    return clamp01(next);
}

/// java: World.updateWeather()V
pub fn updateWeather(self: *World) void {
    if (self.worldProvider().has_no_sky) return;
    if (self.field_27168_f > 0) self.field_27168_f -= 1;

    const info = self.worldInfo();
    var thunder_time = info.getThunderTime();
    if (thunder_time <= 0) {
        if (info.getThundering()) {
            info.setThunderTime(self.rand.nextIntBound(12000) + 3600);
        } else {
            info.setThunderTime(self.rand.nextIntBound(168000) + 12000);
        }
    } else {
        thunder_time -= 1;
        info.setThunderTime(thunder_time);
        if (thunder_time <= 0) info.setThundering(!info.getThundering());
    }

    var rain_time = info.getRainTime();
    if (rain_time <= 0) {
        if (info.getRaining()) {
            info.setRainTime(self.rand.nextIntBound(12000) + 12000);
        } else {
            info.setRainTime(self.rand.nextIntBound(168000) + 12000);
        }
    } else {
        rain_time -= 1;
        info.setRainTime(rain_time);
        if (rain_time <= 0) info.setRaining(!info.getRaining());
    }

    self.prev_raining_strength = self.raining_strength;
    self.raining_strength = stepStrength(self.raining_strength, info.getRaining());
    self.prev_thundering_strength = self.thundering_strength;
    self.thundering_strength = stepStrength(self.thundering_strength, info.getThundering());
}

/// java: World.stopPrecipitation()V
fn stopPrecipitation(self: *World) void {
    self.worldInfo().setRainTime(0);
    self.worldInfo().setRaining(false);
    self.worldInfo().setThunderTime(0);
    self.worldInfo().setThundering(false);
}

// Steps the block-position generator and drops its two low bits.
fn nextRandomPos(self: *World) i32 {
    self.field_9437_g = self.field_9437_g *% 3 +% 1013904223;
    return self.field_9437_g >> 2;
}

/// java: World.updateBlocksAndPlayCaveSounds()V
pub fn updateBlocksAndPlayCaveSounds(self: *World) void {
    self.positions_to_update.clear(self.gpa);

    var p: usize = 0;
    while (p < self.player_entities.items.len) : (p += 1) {
        const player = oop.cast(Entity, self.player_entities.items[p]);
        const px = MathHelper.floorDouble(player.pos_x / 16.0);
        const pz = MathHelper.floorDouble(player.pos_z / 16.0);
        const range: i32 = 9;

        var dx: i32 = -range;
        while (dx <= range) : (dx += 1) {
            var dz: i32 = -range;
            while (dz <= range) : (dz += 1) {
                _ = self.positions_to_update.add(self.gpa, .init(dx +% px, dz +% pz)) catch @panic("OOM");
            }
        }
    }

    if (self.sound_counter > 0) self.sound_counter -= 1;

    var positions = self.positions_to_update.iterator();
    while (positions.next()) |node| {
        const pos = node.key;
        const base_x = pos.chunk_x_pos *% 16;
        const base_z = pos.chunk_z_pos *% 16;
        const chunk = self.getChunkFromChunkCoords(pos.chunk_x_pos, pos.chunk_z_pos);
        if (self.sound_counter == 0) {
            const bits = self.nextRandomPos();
            var x = bits & 15;
            var z = (bits >> 8) & 15;
            const y = (bits >> 16) & 127;
            const id = oop.virtual(Chunk, "getBlockID", chunk, .{ x, y, z });
            x +%= base_x;
            z +%= base_z;
            if (id == 0) {
                const light = self.getFullBlockLightValue(x, y, z);
                if (light <= self.rand.nextIntBound(8) and self.getSavedLightValue(.sky, x, y, z) <= 0) {
                    const cx = @as(f64, @floatFromInt(x)) + 0.5;
                    const cy = @as(f64, @floatFromInt(y)) + 0.5;
                    const cz = @as(f64, @floatFromInt(z)) + 0.5;
                    if (self.getClosestPlayer(cx, cy, cz, 8.0)) |near| {
                        if (oop.cast(Entity, near).getDistanceSq(cx, cy, cz) > 4.0) {
                            self.playSoundEffect(cx, cy, cz, "ambient.cave.cave", 0.7, 0.8 + self.rand.nextFloat() * 0.2);
                            self.sound_counter = self.rand.nextIntBound(12000) + 6000;
                        }
                    }
                }
            }
        }

        if (self.rand.nextIntBound(100000) == 0 and self.isRaining() and self.func_27160_B()) {
            const bits = self.nextRandomPos();
            const x = base_x +% (bits & 15);
            const z = base_z +% ((bits >> 8) & 15);
            const y = self.getTopSolidOrLiquidBlock(x, z);
            if (self.canBlockBeRainedOn(x, y, z)) {
                const bolt = EntityLightningBolt.init(self, @floatFromInt(x), @floatFromInt(y), @floatFromInt(z));
                _ = oop.virtual(World, "addWeatherEffect", self, .{oop.cast(Entity, bolt)});
                self.field_27168_f = 2;
            }
        }

        if (self.rand.nextIntBound(16) == 0) {
            const bits = self.nextRandomPos();
            const x = bits & 15;
            const z = (bits >> 8) & 15;
            const wx = x +% base_x;
            const wz = z +% base_z;
            const y = self.getTopSolidOrLiquidBlock(wx, wz);
            if (oop.virtual(WorldChunkManager, "getBiomeGenAt", self.getWorldChunkManager(), .{ wx, wz }).getEnableSnow() and y >= 0 and y < 128 and oop.virtual(Chunk, "getSavedLightValue", chunk, .{ EnumSkyBlock.block, x, y, z }) < 10) {
                const below = oop.virtual(Chunk, "getBlockID", chunk, .{ x, y - 1, z });
                const here = oop.virtual(Chunk, "getBlockID", chunk, .{ x, y, z });
                if (self.isRaining() and here == 0 and oop.virtual(Block, "canPlaceBlockAt", Block.blocksList[@intCast(Blocks.id.snow)].?, .{ self, wx, y, wz }) and below != 0 and below != Blocks.id.ice and oop.virtual(Material, "getIsSolid", Block.blocksList[@intCast(below)].?.block_material, .{})) {
                    _ = self.setBlockWithNotify(wx, y, wz, Blocks.id.snow);
                }

                if (below == Blocks.id.waterStill and oop.virtual(Chunk, "getBlockMetadata", chunk, .{ x, y - 1, z }) == 0) {
                    _ = self.setBlockWithNotify(wx, y - 1, wz, Blocks.id.ice);
                }
            }
        }

        for (0..80) |_| {
            const bits = self.nextRandomPos();
            const x = bits & 15;
            const z = (bits >> 8) & 15;
            const y = (bits >> 16) & 127;
            const id: u8 = @bitCast(chunk.blocks[@intCast((x << 11) | (z << 7) | y)]);
            if (Block.tickOnLoad[id]) {
                oop.virtual(Block, "updateTick", Block.blocksList[id].?, .{ self, x +% base_x, y, z +% base_z, &self.rand });
            }
        }
    }
}

/// java: World.TickUpdates(Z)Z
pub fn TickUpdates(self: *World, all: bool) bool {
    var count = self.scheduled_tick_tree_set.items.len;
    if (count != self.scheduled_tick_set.count()) @panic("TickNextTick list out of synch");
    if (count > 1000) count = 1000;

    for (0..count) |_| {
        const first = self.scheduled_tick_tree_set.items[self.scheduled_tick_tree_set.items.len - 1];
        if (!all and first.scheduled_time > self.worldInfo().getWorldTime()) break;

        _ = self.scheduled_tick_tree_set.pop();
        _ = self.scheduled_tick_set.remove(self.gpa, first);
        const entry = first.*;
        self.gpa.destroy(first);
        self.runTick(&entry);
    }

    return self.scheduled_tick_tree_set.items.len != 0;
}

/// java: World.randomDisplayUpdates(III)V (client only)
pub fn randomDisplayUpdates(self: *World, x: i32, y: i32, z: i32) void {
    const range: i32 = 16;
    var rand = java.Random.initUnseeded();

    for (0..1000) |_| {
        const bx = x +% self.spread(range);
        const by = y +% self.spread(range);
        const bz = z +% self.spread(range);
        const id = self.getBlockId(bx, by, bz);
        if (id > 0) {
            oop.virtual(Block, "randomDisplayTick", Block.blocksList[@intCast(id)].?, .{ self, bx, by, bz, &rand });
        }
    }
}

// The chunk columns within 2 blocks of the box, as the entity queries walk them.
fn chunkRange(box: *const AxisAlignedBB) [4]i32 {
    return .{
        MathHelper.floorDouble((box.min_x - 2.0) / 16.0),
        MathHelper.floorDouble((box.max_x + 2.0) / 16.0),
        MathHelper.floorDouble((box.min_z - 2.0) / 16.0),
        MathHelper.floorDouble((box.max_z + 2.0) / 16.0),
    };
}

// The list is the world's and the next call overwrites it, as in Java.
/// java: World.getEntitiesWithinAABBExcludingEntity(LEntity;LAxisAlignedBB;)Ljava/util/List;
pub fn getEntitiesWithinAABBExcludingEntity(self: *World, excluded: ?*Entity, box: *AxisAlignedBB) []const *Entity {
    if (self.hooks) |h| return h.vtable.getEntitiesWithinAABBExcludingEntity(h.ptr, excluded, box);
    self.field_1012_m.clearRetainingCapacity();
    const r = chunkRange(box);
    var x = r[0];
    while (x <= r[1]) : (x +%= 1) {
        var z = r[2];
        while (z <= r[3]) : (z +%= 1) {
            if (self.chunkExists(x, z)) {
                oop.virtual(Chunk, "getEntitiesWithinAABBForEntity", self.getChunkFromChunkCoords(x, z), .{ self.gpa, excluded, box, &self.field_1012_m }) catch @panic("OOM");
            }
        }
    }
    return self.field_1012_m.items;
}

// The caller frees the list with `self.gpa`.
/// java: World.getEntitiesWithinAABB(Ljava/lang/Class;LAxisAlignedBB;)Ljava/util/List;
pub fn getEntitiesWithinAABB(self: *World, comptime T: type, box: *const AxisAlignedBB) []const *Entity {
    const r = chunkRange(box);
    var found: std.ArrayList(*Entity) = .empty;
    var x = r[0];
    while (x <= r[1]) : (x +%= 1) {
        var z = r[2];
        while (z <= r[3]) : (z +%= 1) {
            if (self.chunkExists(x, z)) {
                // EmptyChunk overrides the query to add nothing.
                const chunk = self.getChunkFromChunkCoords(x, z);
                if (chunk.kind != .empty_chunk) chunk.getEntitiesOfTypeWithinAAAB(T, self.gpa, box, &found) catch @panic("OOM");
            }
        }
    }
    return found.toOwnedSlice(self.gpa) catch @panic("OOM");
}

/// java: World.getLoadedEntityList()Ljava/util/List; (client only)
pub fn getLoadedEntityList(self: *World) []const *Entity {
    return self.loaded_entity_list.items;
}

/// java: World.func_698_b(IIILTileEntity;)V
pub fn func_698_b(self: *World, x: i32, y: i32, z: i32, tile: *TileEntity) void {
    if (self.blockExists(x, y, z)) {
        oop.virtual(Chunk, "setChunkModified", self.getChunkFromBlockCoords(x, z), .{});
    }

    var i: usize = 0;
    while (i < self.world_accesses.items.len) : (i += 1) self.world_accesses.items[i].doNothingWithTileEntity(x, y, z, tile);
}

fn isCreature(kind: Entity.Kind, class: CreatureClass) bool {
    return switch (kind) {
        .slime, .mob, .giant_zombie, .ghast, .creeper, .skeleton, .spider, .zombie, .pig_zombie => class == .imob,
        .chicken, .cow, .sheep, .wolf, .pig => class == .entity_animal,
        .squid => class == .entity_water_mob,
        .creature, .flying, .lightning_bolt, .plain, .item, .falling_sand, .tnt_primed, .player, .player_mp, .player_sp, .player_client_mp, .other_player_mp, .boat, .fish, .living, .fireball, .arrow, .snowball, .egg, .minecart, .painting => false,
        .fx, .bubble_fx, .digging_fx, .explode_fx, .flame_fx, .footstep_fx, .heart_fx, .lava_fx, .note_fx, .pickup_fx, .portal_fx, .rain_fx, .reddust_fx, .slime_fx, .smoke_fx, .snow_shovel_fx, .splash_fx => false,
    };
}

/// java: World.countEntities(Ljava/lang/Class;)I
pub fn countEntities(self: *World, class: CreatureClass) i32 {
    if (self.spawn_hooks) |h| return h.vtable.countEntities(h.ptr, class);
    var count: i32 = 0;
    for (self.loaded_entity_list.items) |entity| {
        if (isCreature(entity.kind, class)) count +%= 1;
    }
    return count;
}

/// java: World.func_636_a(Ljava/util/List;)V
pub fn func_636_a(self: *World, entities: []const *Entity) void {
    if (self.chunk_hooks) |h| return h.vtable.func_636_a(h.ptr, entities);
    self.loaded_entity_list.appendSlice(self.gpa, entities) catch @panic("OOM");
    for (entities) |entity| oop.virtual(World, "obtainEntitySkin", self, .{entity});
}

/// java: World.func_632_b(Ljava/util/List;)V
pub fn func_632_b(self: *World, entities: []const *Entity) void {
    if (self.chunk_hooks) |h| return h.vtable.func_632_b(h.ptr, entities);
    self.unloaded_entity_list.appendSlice(self.gpa, entities) catch @panic("OOM");
}

/// java: World.func_656_j()V (client only)
pub fn func_656_j(self: *World) anyerror!void {
    while (try self.chunk_provider.?.unload100OldestChunks()) {}
}

/// java: World.canBlockBePlacedAt(IIIIZI)Z
pub fn canBlockBePlacedAt(self: *World, id: i32, x: i32, y: i32, z: i32, ignore_box: bool, face: i32) bool {
    if (self.hooks) |h| return h.vtable.canBlockBePlacedAt(h.ptr, id, x, y, z, ignore_box, face);
    var there = Block.blocksList[@intCast(self.getBlockId(x, y, z))];
    const block = Block.blocksList[@intCast(id)];
    var box = oop.virtual(Block, "getCollisionBoundingBoxFromPool", block.?, .{ self, x, y, z });
    if (ignore_box) box = null;

    if (box != null and !self.checkIfAABBIsClear(box.?)) return false;
    if (there) |t| {
        const replaced = [_]i32{ Blocks.id.waterMoving, Blocks.id.waterStill, Blocks.id.lavaMoving, Blocks.id.lavaStill, Blocks.id.fire, Blocks.id.snow };
        if (std.mem.findScalar(i32, &replaced, t.block_id) != null) there = null;
    }

    return id > 0 and there == null and oop.virtual(Block, "canPlaceBlockOnSide", block.?, .{ self, x, y, z, face });
}

// A box of `radius` blocks around the entity, for the path finders.
fn pathCache(self: *World, entity: *Entity, radius: i32) ChunkCache {
    const x = MathHelper.floorDouble(entity.pos_x);
    const y = MathHelper.floorDouble(entity.pos_y);
    const z = MathHelper.floorDouble(entity.pos_z);
    return ChunkCache.init(self.gpa, self, x -% radius, y -% radius, z -% radius, x +% radius, y +% radius, z +% radius) catch @panic("OOM");
}

/// java: World.getPathToEntity(LEntity;LEntity;F)LPathEntity;
pub fn getPathToEntity(self: *World, entity: *Entity, target: *Entity, range: f32) ?*PathEntity {
    if (self.path_hook) |hook| return hook(self, entity, target, 0, 0, 0, range);
    var cache = self.pathCache(entity, int.f2i(range + 16.0));
    defer cache.deinit(self.gpa);
    var finder = Pathfinder.init(self.gpa, .from(ChunkCache, &cache)) catch @panic("OOM");
    defer finder.deinit();
    return finder.createEntityPathTo(entity, target, range) catch @panic("OOM");
}

/// java: World.getEntityPathToXYZ(LEntity;IIIF)LPathEntity;
pub fn getEntityPathToXYZ(self: *World, entity: *Entity, x: i32, y: i32, z: i32, range: f32) ?*PathEntity {
    if (self.path_hook) |hook| return hook(self, entity, null, x, y, z, range);
    var cache = self.pathCache(entity, int.f2i(range + 8.0));
    defer cache.deinit(self.gpa);
    var finder = Pathfinder.init(self.gpa, .from(ChunkCache, &cache)) catch @panic("OOM");
    defer finder.deinit();
    return finder.createEntityPathToXYZ(entity, x, y, z, range) catch @panic("OOM");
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

/// java: World.getClosestPlayerToEntity(LEntity;D)LEntityPlayer;
pub fn getClosestPlayerToEntity(self: *World, entity: *Entity, radius: f64) ?*EntityPlayer {
    return self.getClosestPlayer(entity.pos_x, entity.pos_y, entity.pos_z, radius);
}

/// java: World.getClosestPlayer(DDDD)LEntityPlayer;
pub fn getClosestPlayer(self: *World, x: f64, y: f64, z: f64, radius: f64) ?*EntityPlayer {
    if (self.spawn_hooks) |h| return h.vtable.getClosestPlayer(h.ptr, x, y, z, radius);
    var best: f64 = -1.0;
    var found: ?*EntityPlayer = null;
    for (self.player_entities.items) |player| {
        const distance = oop.cast(Entity, player).getDistanceSq(x, y, z);
        if ((radius < 0.0 or distance < radius * radius) and (best == -1.0 or distance < best)) {
            best = distance;
            found = player;
        }
    }
    return found;
}

/// java: World.getPlayerEntityByName(Ljava/lang/String;)LEntityPlayer;
pub fn getPlayerEntityByName(self: *World, name: []const u8) ?*EntityPlayer {
    for (self.player_entities.items) |player| {
        if (std.mem.eql(u8, name, player.username)) return player;
    }
    return null;
}

// The part of the box [x, x + size) inside one chunk column or the world's height.
fn span(start: i32, size: i32, origin: i32, limit: i32) [2]i32 {
    var from = start -% origin;
    var to = start +% size -% origin;
    if (from < 0) from = 0;
    if (to > limit) to = limit;
    return .{ from, to };
}

/// java: World.setChunkData(IIIIII[B)V (client only)
pub fn setChunkData(self: *World, x: i32, y: i32, z: i32, x_size: i32, y_size: i32, z_size: i32, data: []const i8) void {
    const cx1 = (x +% x_size -% 1) >> 4;
    const cz1 = (z +% z_size -% 1) >> 4;
    var offset: i32 = 0;
    const ys = span(y, y_size, 0, 128);

    var cx = x >> 4;
    while (cx <= cx1) : (cx +%= 1) {
        const xs = span(x, x_size, cx *% 16, 16);
        var cz = z >> 4;
        while (cz <= cz1) : (cz +%= 1) {
            const zs = span(z, z_size, cz *% 16, 16);
            offset = oop.virtual(Chunk, "setChunkData", self.getChunkFromChunkCoords(cx, cz), .{ data, xs[0], ys[0], zs[0], xs[1], ys[1], zs[1], offset });
            self.markBlocksDirty(cx *% 16 +% xs[0], ys[0], cz *% 16 +% zs[0], cx *% 16 +% xs[1], ys[1], cz *% 16 +% zs[1]);
        }
    }
}

// The caller frees the array.
/// java: World.getChunkData(IIIIII)[B (server only)
pub fn getChunkData(self: *World, gpa: std.mem.Allocator, x: i32, y: i32, z: i32, x_size: i32, y_size: i32, z_size: i32) std.mem.Allocator.Error![]i8 {
    const data = try gpa.alloc(i8, @intCast(int.idiv(x_size *% y_size *% z_size *% 5, 2)));
    @memset(data, 0);
    const cx1 = (x +% x_size -% 1) >> 4;
    const cz1 = (z +% z_size -% 1) >> 4;
    var offset: i32 = 0;
    const ys = span(y, y_size, 0, 128);

    var cx = x >> 4;
    while (cx <= cx1) : (cx +%= 1) {
        const xs = span(x, x_size, cx *% 16, 16);
        var cz = z >> 4;
        while (cz <= cz1) : (cz +%= 1) {
            const zs = span(z, z_size, cz *% 16, 16);
            offset = oop.virtual(Chunk, "getChunkData", self.getChunkFromChunkCoords(cx, cz), .{ data, xs[0], ys[0], zs[0], xs[1], ys[1], zs[1], offset });
        }
    }

    return data;
}

pub fn sendQuittingDisconnectingPacket(self: *World) void {
    if (self.kind == .client) return oop.cast(WorldClient, self).sendQuittingDisconnectingPacket();
    self.superSendQuittingDisconnectingPacket();
}

/// java: World.sendQuittingDisconnectingPacket()V (client only)
pub fn superSendQuittingDisconnectingPacket(_: *World) void {}

/// java: World.checkSessionLock()V
pub fn checkSessionLock(self: *World) anyerror!void {
    if (self.session_lock) |lock| return lock(self);
    try self.save_handler.?.checkSessionLock();
}

/// java: World.setWorldTime(J)V
pub fn setWorldTime(self: *World, time: i64) void {
    self.worldInfo().setWorldTime(time);
}

// Every entry moves by the same amount, so the tree keeps its order.
/// java: World.func_32005_b(J)V (server only)
pub fn func_32005_b(self: *World, time: i64) void {
    const delta = time -% self.worldInfo().getWorldTime();
    for (self.scheduled_tick_tree_set.items) |entry| entry.scheduled_time +%= delta;
    self.setWorldTime(time);
}

/// java: World.getRandomSeed()J
pub fn getRandomSeed(self: *const World) i64 {
    if (self.world_info) |info| return info.getRandomSeed();
    return self.random_seed;
}

/// java: World.getWorldTime()J
pub fn getWorldTime(self: *World) i64 {
    if (self.hooks) |h| return h.vtable.getWorldTime(h.ptr);
    return self.worldInfo().getWorldTime();
}

/// java: World.getSpawnPoint()LChunkCoordinates;
pub fn getSpawnPoint(self: *World) ChunkCoordinates {
    if (self.spawn_hooks) |h| return h.vtable.getSpawnPoint(h.ptr);
    const info = self.worldInfo();
    return .init(info.getSpawnX(), info.getSpawnY(), info.getSpawnZ());
}

/// java: World.setSpawnPoint(LChunkCoordinates;)V (client only)
pub fn setSpawnPoint(self: *World, point: ChunkCoordinates) void {
    self.worldInfo().setSpawn(point.x, point.y, point.z);
}

/// java: World.joinEntityInSurroundings(LEntity;)V (client only)
pub fn joinEntityInSurroundings(self: *World, entity: *Entity) void {
    const cx = MathHelper.floorDouble(entity.pos_x / 16.0);
    const cz = MathHelper.floorDouble(entity.pos_z / 16.0);
    const range: i32 = 2;

    var x = cx -% range;
    while (x <= cx +% range) : (x +%= 1) {
        var z = cz -% range;
        while (z <= cz +% range) : (z +%= 1) _ = self.getChunkFromChunkCoords(x, z);
    }

    for (self.loaded_entity_list.items) |other| {
        if (other.entity_id == entity.entity_id) break;
    } else self.loaded_entity_list.append(self.gpa, entity) catch @panic("OOM");
}

/// java: World.func_6466_a(LEntityPlayer;III)Z
pub fn func_6466_a(self: *World, _: *EntityPlayer, x: i32, y: i32, z: i32) bool {
    if (self.mine_check) |check| return check(self, x, y, z);
    return true;
}

/// java: World.func_9425_a(LEntity;B)V
pub fn func_9425_a(_: *World, _: *Entity, _: i8) void {}

/// java: World.updateEntityList()V (client only)
pub fn updateEntityList(self: *World) void {
    self.removeUnloaded();

    var i: usize = 0;
    while (i < self.loaded_entity_list.items.len) {
        const entity = self.loaded_entity_list.items[i];
        if (entity.ridingEntity()) |mount| {
            if (!mount.is_dead and mount.riddenByEntity() == entity) {
                i += 1;
                continue;
            }

            mount.ridden_by_entity = null;
            entity.riding_entity = null;
        }

        if (entity.is_dead) {
            self.removeFromChunk(entity);
            _ = self.loaded_entity_list.orderedRemove(i);
            oop.virtual(World, "releaseEntitySkin", self, .{entity});
        } else i += 1;
    }
}

/// java: World.getIChunkProvider()LIChunkProvider;
pub fn getIChunkProvider(self: *World) ?IChunkProvider {
    return self.chunk_provider;
}

/// java: World.playNoteAt(IIIII)V
pub fn playNoteAt(self: *World, x: i32, y: i32, z: i32, instrument: i32, note: i32) void {
    if (self.hooks) |h| return h.vtable.playNoteAt(h.ptr, x, y, z, instrument, note);
    const id = self.getBlockId(x, y, z);
    if (id > 0) {
        oop.virtual(Block, "playBlock", Block.blocksList[@intCast(id)].?, .{ self, x, y, z, instrument, note });
    }
}

/// java: World.getWorldInfo()LWorldInfo;
pub fn worldInfo(self: *World) *WorldInfo {
    return self.world_info.?;
}

/// java: World.getWorldFile()LISaveHandler; (server only)
pub fn getWorldFile(self: *World) ?ISaveHandler {
    return self.save_handler;
}

/// java: World.updateAllPlayersSleepingFlag()V
pub fn updateAllPlayersSleepingFlag(self: *World) void {
    self.all_players_sleeping = self.player_entities.items.len != 0;
    for (self.player_entities.items) |player| {
        if (!player.isPlayerSleeping()) {
            self.all_players_sleeping = false;
            break;
        }
    }
}

/// java: World.wakeUpAllPlayers()V
pub fn wakeUpAllPlayers(self: *World) void {
    self.all_players_sleeping = false;
    for (self.player_entities.items) |player| {
        if (player.isPlayerSleeping()) oop.virtual(EntityPlayer, "wakeUpPlayer", player, .{ false, false, true });
    }
    self.stopPrecipitation();
}

/// java: World.isAllPlayersFullyAsleep()Z
pub fn isAllPlayersFullyAsleep(self: *World) bool {
    if (self.all_players_sleeping and !self.isMultiplayerWorld()) {
        for (self.player_entities.items) |player| {
            if (!player.isPlayerFullyAsleep()) return false;
        }
        return true;
    } else {
        return false;
    }
}

/// java: World.func_27166_f(F)F
pub fn func_27166_f(self: *World, partial: f32) f32 {
    return (self.prev_thundering_strength + (self.thundering_strength - self.prev_thundering_strength) * partial) * self.func_27162_g(partial);
}

/// java: World.func_27162_g(F)F
pub fn func_27162_g(self: *World, partial: f32) f32 {
    return self.prev_raining_strength + (self.raining_strength - self.prev_raining_strength) * partial;
}

/// java: World.func_27158_h(F)V (client only)
pub fn func_27158_h(self: *World, strength: f32) void {
    self.prev_raining_strength = strength;
    self.raining_strength = strength;
}

/// java: World.func_27160_B()Z
pub fn func_27160_B(self: *World) bool {
    return @as(f64, self.func_27166_f(1.0)) > 0.9;
}

/// java: World.func_27161_C()Z
pub fn isRaining(self: *World) bool {
    if (self.hooks) |h| return h.vtable.isRaining(h.ptr);
    return @as(f64, self.func_27162_g(1.0)) > 0.2;
}

/// java: World.canBlockBeRainedOn(III)Z
pub fn canBlockBeRainedOn(self: *World, x: i32, y: i32, z: i32) bool {
    if (self.hooks) |h| return h.vtable.canBlockBeRainedOn(h.ptr, x, y, z);
    if (!self.isRaining()) return false;
    if (!self.canBlockSeeTheSky(x, y, z)) return false;
    // The server asks getTopSolidOrLiquidBlock here, which is the client's findTopSolidBlock.
    if (self.getTopSolidOrLiquidBlock(x, z) > y) return false;
    const biome = oop.virtual(WorldChunkManager, "getBiomeGenAt", self.getWorldChunkManager(), .{ x, z });
    return if (biome.getEnableSnow()) false else biome.canSpawnLightningBolt();
}

/// java: World.setItemData(Ljava/lang/String;LMapDataBase;)V
pub fn setItemData(self: *World, name: []const u8, data: *MapData) void {
    self.mapStorage().setData(name, &data.base) catch @panic("OutOfMemory");
}

/// java: World.loadItemData(Ljava/lang/Class;Ljava/lang/String;)LMapDataBase;
pub fn loadItemData(self: *World, comptime T: type, name: []const u8) ?*T {
    const data = self.mapStorage().loadData(T, name) catch @panic("OutOfMemory");
    return oop.cast(T, data orelse return null);
}

/// java: World.getUniqueDataId(Ljava/lang/String;)I
pub fn getUniqueDataId(self: *World, name: []const u8) i32 {
    return self.mapStorage().getUniqueDataId(name) catch @panic("OutOfMemory");
}

/// java: World.func_28106_e(IIIII)V
pub fn playAuxSFX(self: *World, event: i32, x: i32, y: i32, z: i32, data: i32) void {
    if (self.hooks) |h| return h.vtable.playAuxSFX(h.ptr, event, x, y, z, data);
    self.playAuxSFXFrom(null, event, x, y, z, data);
}

/// java: World.func_28107_a(LEntityPlayer;IIIII)V
pub fn playAuxSFXFrom(self: *World, player: ?*EntityPlayer, event: i32, x: i32, y: i32, z: i32, data: i32) void {
    if (self.hooks) |h| return h.vtable.playAuxSFXFrom(h.ptr, player, event, x, y, z, data);
    var i: usize = 0;
    while (i < self.world_accesses.items.len) : (i += 1) {
        self.world_accesses.items[i].playAuxSFX(player, event, x, y, z, data);
    }
}

pub fn blockAccess(self: *World) IBlockAccess {
    return self.access orelse .from(World, self);
}

// The field `multiplayerWorld` of the Java sources, whatever its side calls it.
pub fn isMultiplayerWorld(self: *const World) bool {
    return if (client) self.multiplayer_world else self.singleplayer_world;
}

// The field `worldProvider.isHellWorld`; `hell_world` answers for it in tests.
pub fn isHellWorld(self: *World) bool {
    return self.hell_world orelse self.worldProvider().is_hell_world;
}

// `worldProvider.canRespawnHere()`.
pub fn canRespawnHere(self: *World) bool {
    return oop.virtual(WorldProvider, "canRespawnHere", self.worldProvider(), .{});
}

// The field `playerEntities`.
pub fn playerEntities(self: *World) []const *EntityPlayer {
    if (self.spawn_hooks) |h| return h.vtable.playerEntities(h.ptr);
    return self.player_entities.items;
}

pub fn worldProvider(self: *World) *WorldProvider {
    return self.provider.?;
}

pub fn mapStorage(self: *World) *MapStorage {
    return self.map_storage.?;
}
