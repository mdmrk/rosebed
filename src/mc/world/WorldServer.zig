const std = @import("std");

const java = @import("java");
const oop = java.oop;

const TileEntity = @import("../block/TileEntity.zig");
const Entity = @import("../entity/Entity.zig");
const EntityAnimal = @import("../entity/EntityAnimal.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const EntityWaterMob = @import("../entity/EntityWaterMob.zig");
const Packet38EntityStatus = @import("../net/Packet38EntityStatus.zig");
const Packet54PlayNoteBlock = @import("../net/Packet54PlayNoteBlock.zig");
const Packet60Explosion = @import("../net/Packet60Explosion.zig");
const Packet70Bed = @import("../net/Packet70Bed.zig");
const Packet71Weather = @import("../net/Packet71Weather.zig");
const MinecraftServer = @import("../server/MinecraftServer.zig");
const MCHash = @import("../util/MCHash.zig");
const MathHelper = @import("../util/MathHelper.zig");
const ChunkProviderServer = @import("ChunkProviderServer.zig");
const Explosion = @import("Explosion.zig");
const IChunkProvider = @import("IChunkProvider.zig");
const ISaveHandler = @import("ISaveHandler.zig");
const World = @import("World.zig");
const WorldProvider = @import("WorldProvider.zig");

const WorldServer = @This();

pub const Base = World;

base: World,
chunk_provider_server: ?*ChunkProviderServer = null,
field_819_z: bool = false,
level_saving: bool = false,
mc_server: *MinecraftServer = undefined,
field_20912_e: MCHash = undefined,

/// java: WorldServer.<init>(LMinecraftServer;LISaveHandler;Ljava/lang/String;IJ)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, mc_server: *MinecraftServer, save_handler: ISaveHandler, name: []const u8, dimension: i32, seed: i64) !*WorldServer {
    const self = try gpa.create(WorldServer);
    errdefer gpa.destroy(self);
    try self.construct(.server, gpa, io, mc_server, save_handler, name, dimension, seed);
    return self;
}

// The constructor in place, so that a subclass can run it inside its own object.
pub fn construct(self: *WorldServer, kind: World.Kind, gpa: std.mem.Allocator, io: std.Io, mc_server: *MinecraftServer, save_handler: ISaveHandler, name: []const u8, dimension: i32, seed: i64) !void {
    self.* = .{ .base = World.initFields(gpa, io) };
    self.base.kind = kind;
    errdefer {
        self.freeChunkProvider();
        self.base.deinitContents();
    }
    const provider = try WorldProvider.getProviderForDimension(gpa, dimension);
    try self.base.construct(io, save_handler, name, seed, provider);
    self.mc_server = mc_server;
    self.field_20912_e = try .init(gpa);
}

fn freeChunkProvider(self: *WorldServer) void {
    if (self.chunk_provider_server) |provider| {
        provider.deinit();
        self.base.gpa.destroy(provider);
        self.chunk_provider_server = null;
    }
}

// Frees what the constructor made, not the object itself.
pub fn deinitContents(self: *WorldServer) void {
    self.freeChunkProvider();
    self.field_20912_e.deinit(self.base.gpa);
    self.base.deinitContents();
}

pub fn destroy(self: *WorldServer) void {
    const gpa = self.base.gpa;
    self.deinitContents();
    gpa.destroy(self);
}

/// java: WorldServer.updateEntityWithOptionalForce(LEntity;Z)V
pub fn updateEntityWithOptionalForce(self: *WorldServer, entity: *Entity, force: bool) void {
    if (!self.mc_server.spawn_peaceful_mobs and (oop.instanceOf(EntityAnimal, entity) or oop.instanceOf(EntityWaterMob, entity))) {
        oop.virtual(Entity, "setEntityDead", entity, .{});
    }

    const rider = entity.riddenByEntity();
    if (rider == null or !oop.instanceOf(EntityPlayer, rider.?)) {
        oop.super(WorldServer, "updateEntityWithOptionalForce", self, .{ entity, force });
    }
}

/// java: WorldServer.func_12017_b(LEntity;Z)V
pub fn func_12017_b(self: *WorldServer, entity: *Entity, force: bool) void {
    oop.super(WorldServer, "updateEntityWithOptionalForce", self, .{ entity, force });
}

/// java: WorldServer.getChunkProvider()LIChunkProvider;
pub fn getChunkProvider(self: *WorldServer) anyerror!IChunkProvider {
    const gpa = self.base.gpa;
    const loader = try self.base.save_handler.?.getChunkLoader(self.base.worldProvider());
    const provider = try gpa.create(ChunkProviderServer);
    errdefer gpa.destroy(provider);
    provider.* = try .init(gpa, self, loader, try oop.virtual(WorldProvider, "getChunkProvider", self.base.worldProvider(), .{}));
    self.chunk_provider_server = provider;
    return provider.iface();
}

/// java: WorldServer.getTileEntityList(IIIIII)Ljava/util/List;
/// Upper bounds excluded; the caller frees the list.
pub fn getTileEntityList(self: *const WorldServer, gpa: std.mem.Allocator, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32) !std.ArrayList(*TileEntity) {
    var list: std.ArrayList(*TileEntity) = .empty;
    errdefer list.deinit(gpa);
    var i: usize = 0;
    while (i < self.base.loaded_tile_entity_list.items.len) : (i += 1) {
        const tile = self.base.loaded_tile_entity_list.items[i];
        if (tile.x_coord >= x0 and tile.y_coord >= y0 and tile.z_coord >= z0 and tile.x_coord < x1 and tile.y_coord < y1 and tile.z_coord < z1) {
            try list.append(gpa, tile);
        }
    }
    return list;
}

/// java: WorldServer.canMineBlock(LEntityPlayer;III)Z
pub fn func_6466_a(self: *WorldServer, player: *EntityPlayer, x: i32, _: i32, z: i32) bool {
    const dx = java.int.f2i(MathHelper.abs(@floatFromInt(x -% self.base.worldInfo().getSpawnX())));
    var distance = java.int.f2i(MathHelper.abs(@floatFromInt(z -% self.base.worldInfo().getSpawnZ())));
    if (dx > distance) distance = dx;

    return distance > 16 or self.mc_server.config_manager.?.isOp(player.username) catch @panic("OOM");
}

/// java: WorldServer.obtainEntitySkin(LEntity;)V
pub fn obtainEntitySkin(self: *WorldServer, entity: *Entity) void {
    oop.super(WorldServer, "obtainEntitySkin", self, .{entity});
    self.field_20912_e.addKey(self.base.gpa, entity.entity_id, entity) catch @panic("OOM");
}

/// java: WorldServer.releaseEntitySkin(LEntity;)V
pub fn releaseEntitySkin(self: *WorldServer, entity: *Entity) void {
    oop.super(WorldServer, "releaseEntitySkin", self, .{entity});
    _ = self.field_20912_e.removeObject(entity.entity_id);
}

/// java: WorldServer.func_6158_a(I)LEntity;
pub fn func_6158_a(self: *WorldServer, id: i32) ?*Entity {
    return @ptrCast(@alignCast(self.field_20912_e.lookup(id)));
}

/// java: WorldServer.addLightningBolt(LEntity;)Z
pub fn addWeatherEffect(self: *WorldServer, entity: *Entity) bool {
    if (oop.super(WorldServer, "addWeatherEffect", self, .{entity})) {
        const packet = Packet71Weather.initEntity(self.base.gpa, entity) catch @panic("OOM");
        defer packet.base.release();
        self.mc_server.config_manager.?.sendPacketToPlayersAroundPoint(entity.pos_x, entity.pos_y, entity.pos_z, 512.0, self.base.worldProvider().world_type, &packet.base) catch |e| @panic(@errorName(e));
        return true;
    } else {
        return false;
    }
}

/// java: WorldServer.sendTrackedEntityStatusUpdatePacket(LEntity;B)V
pub fn func_9425_a(self: *WorldServer, entity: *Entity, status: i8) void {
    const packet = Packet38EntityStatus.initStatus(self.base.gpa, entity.entity_id, status) catch @panic("OOM");
    defer packet.base.release();
    self.mc_server.getEntityTracker(self.base.worldProvider().world_type).sendPacketToTrackedPlayersAndTrackedEntity(entity, &packet.base) catch |e| @panic(@errorName(e));
}

/// java: WorldServer.newExplosion(LEntity;DDDFZ)LExplosion;
pub fn newExplosion(self: *WorldServer, exploder: ?*Entity, x: f64, y: f64, z: f64, size: f32, flaming: bool) void {
    const gpa = std.heap.smp_allocator;
    var explosion: Explosion = .init(&self.base, exploder, x, y, z, size);
    defer explosion.deinit(gpa);
    explosion.is_flaming = flaming;
    explosion.doExplosionA(gpa) catch @panic("OOM");
    explosion.doExplosionB(gpa, false) catch @panic("OOM");
    const packet = Packet60Explosion.initExplosion(self.base.gpa, x, y, z, size, &explosion.destroyed_block_positions) catch @panic("OOM");
    defer packet.base.release();
    self.mc_server.config_manager.?.sendPacketToPlayersAroundPoint(x, y, z, 64.0, self.base.worldProvider().world_type, &packet.base) catch |e| @panic(@errorName(e));
}

/// java: WorldServer.playNoteAt(IIIII)V
pub fn playNoteAt(self: *WorldServer, x: i32, y: i32, z: i32, instrument: i32, note: i32) void {
    oop.super(WorldServer, "playNoteAt", self, .{ x, y, z, instrument, note });
    const packet = Packet54PlayNoteBlock.initNote(self.base.gpa, x, y, z, instrument, note) catch @panic("OOM");
    defer packet.base.release();
    self.mc_server.config_manager.?.sendPacketToPlayersAroundPoint(@floatFromInt(x), @floatFromInt(y), @floatFromInt(z), 64.0, self.base.worldProvider().world_type, &packet.base) catch |e| @panic(@errorName(e));
}

/// java: WorldServer.func_30006_w()V
pub fn func_30006_w(self: *WorldServer) void {
    if (self.base.save_handler) |handler| handler.flush();
}

/// java: WorldServer.updateWeather()V
pub fn updateWeather(self: *WorldServer) void {
    const was_raining = self.base.isRaining();
    oop.super(WorldServer, "updateWeather", self, .{});
    if (was_raining != self.base.isRaining()) {
        const packet = Packet70Bed.initReason(self.base.gpa, if (was_raining) 2 else 1) catch @panic("OOM");
        defer packet.base.release();
        self.mc_server.config_manager.?.sendPacketToAllPlayers(&packet.base) catch |e| @panic(@errorName(e));
    }
}
