const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const MapStorage = @import("../mapdata/MapStorage.zig");
const Packet = @import("../net/Packet.zig");
const Packet255KickDisconnect = @import("../net/Packet255KickDisconnect.zig");
const ChunkCoordinates = @import("../util/ChunkCoordinates.zig");
const MCHash = @import("../util/MCHash.zig");
const ChunkProviderClient = @import("ChunkProviderClient.zig");
const IChunkProvider = @import("IChunkProvider.zig");
const SaveHandlerMP = @import("SaveHandlerMP.zig");
const World = @import("World.zig");
const WorldBlockPositionType = @import("WorldBlockPositionType.zig");
const WorldProvider = @import("WorldProvider.zig");

const WorldClient = @This();

pub const Base = World;

// TODO(port: NetClientHandler)
pub const NetClientHandler = struct {
    field_28118_b: *MapStorage,
    processReadPackets: *const fn (*NetClientHandler) anyerror!void,
    // Takes the reference to the packet.
    func_28117_a: *const fn (*NetClientHandler, *Packet) void,
};

const EntityContext = struct {
    pub fn hashCode(k: *Entity) i32 {
        return k.hashCode();
    }
    pub fn equals(a: *Entity, b: *Entity) bool {
        return a == b or a.equals(b);
    }
};

pub const EntitySet = java.HashSet(*Entity, EntityContext);

base: World,
field_1057_z: std.ArrayList(WorldBlockPositionType) = .empty,
send_queue: *NetClientHandler,
field_20915_c: ?*ChunkProviderClient = null,
field_1055_d: MCHash,
field_20914_e: EntitySet = .empty,
field_1053_f: EntitySet = .empty,
save_handler_mp: SaveHandlerMP,

/// java: WorldClient.<init>(LNetClientHandler;JI)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, send_queue: *NetClientHandler, seed: i64, dimension: i32) !*WorldClient {
    const self = try gpa.create(WorldClient);
    errdefer gpa.destroy(self);
    var hash = try MCHash.init(gpa);
    errdefer hash.deinit(gpa);
    self.* = .{ .base = World.initFields(gpa, io), .send_queue = send_queue, .field_1055_d = hash, .save_handler_mp = .init() };
    self.base.kind = .client;
    errdefer self.deinitContents();
    const provider = (try WorldProvider.getProviderForDimension(gpa, dimension)).?;
    try self.base.constructWithProvider(io, .from(SaveHandlerMP, &self.save_handler_mp), "MpServer", provider, seed);
    self.base.setSpawnPoint(ChunkCoordinates.init(8, 64, 8));
    // The handler owns its storage: the one the constructor made is garbage in Java.
    const made = self.base.map_storage.?;
    made.deinit();
    gpa.destroy(made);
    self.base.map_storage = send_queue.field_28118_b;
    return self;
}

pub fn deinit(self: *WorldClient) void {
    const gpa = self.base.gpa;
    self.base.map_storage = null;
    self.deinitContents();
    self.field_1055_d.deinit(gpa);
    gpa.destroy(self);
}

fn deinitContents(self: *WorldClient) void {
    const gpa = self.base.gpa;
    self.field_1057_z.deinit(gpa);
    self.field_20914_e.deinit(gpa);
    self.field_1053_f.deinit(gpa);
    if (self.field_20915_c) |p| {
        p.deinit();
        gpa.destroy(p);
    }
    self.base.deinitContents();
}

/// java: WorldClient.tick()V
pub fn tick(self: *WorldClient) anyerror!void {
    self.base.setWorldTime(self.base.getWorldTime() +% 1);
    const var1 = self.base.calculateSkylightSubtracted(1.0);
    if (var1 != self.base.skylight_subtracted) {
        self.base.skylight_subtracted = var1;

        var var2: usize = 0;
        while (var2 < self.base.world_accesses.items.len) : (var2 += 1) {
            self.base.world_accesses.items[var2].updateAllRenderers();
        }
    }

    var n: i32 = 0;
    while (n < 10 and self.field_1053_f.count() != 0) : (n += 1) {
        var it = self.field_1053_f.iterator();
        const var3 = it.next().?.key;
        if (!self.isLoaded(var3)) {
            _ = self.entityJoinedWorld(var3);
        }
    }

    try self.send_queue.processReadPackets(self.send_queue);

    var i: usize = 0;
    while (i < self.field_1057_z.items.len) {
        self.field_1057_z.items[i].field_1206_d -%= 1;
        // A copy: setting the block may append to the list.
        const var4 = self.field_1057_z.items[i];
        if (var4.field_1206_d == 0) {
            _ = self.base.superSetBlockAndMetadata(var4.field_1202_a, var4.field_1201_b, var4.field_1207_c, var4.field_1205_e, var4.field_1204_f);
            self.base.markBlockNeedsUpdate(var4.field_1202_a, var4.field_1201_b, var4.field_1207_c);
            _ = self.field_1057_z.orderedRemove(i);
        } else i += 1;
    }
}

// ArrayList.contains of the loaded entities: by `equals`, not identity.
fn isLoaded(self: *WorldClient, entity: *Entity) bool {
    for (self.base.loaded_entity_list.items) |e| {
        if (entity.equals(e)) return true;
    }
    return false;
}

/// java: WorldClient.func_711_c(IIIIII)V
pub fn func_711_c(self: *WorldClient, x0: i32, y0: i32, z0: i32, x1: i32, y1: i32, z1: i32) void {
    var i: usize = 0;
    while (i < self.field_1057_z.items.len) {
        const var8 = self.field_1057_z.items[i];
        if (var8.field_1202_a >= x0 and var8.field_1201_b >= y0 and var8.field_1207_c >= z0 and var8.field_1202_a <= x1 and var8.field_1201_b <= y1 and var8.field_1207_c <= z1) {
            _ = self.field_1057_z.orderedRemove(i);
        } else i += 1;
    }
}

/// java: WorldClient.getChunkProvider()LIChunkProvider;
pub fn getChunkProvider(self: *WorldClient) anyerror!IChunkProvider {
    const gpa = self.base.gpa;
    const made = try gpa.create(ChunkProviderClient);
    errdefer gpa.destroy(made);
    made.* = try ChunkProviderClient.init(gpa, &self.base);
    self.field_20915_c = made;
    return made.iface();
}

/// java: WorldClient.setSpawnLocation()V
pub fn setSpawnLocation(self: *WorldClient) void {
    self.base.setSpawnPoint(ChunkCoordinates.init(8, 64, 8));
}

/// java: WorldClient.updateBlocksAndPlayCaveSounds()V
pub fn updateBlocksAndPlayCaveSounds(_: *WorldClient) void {}

/// java: WorldClient.scheduleBlockUpdate(IIIII)V
pub fn scheduleBlockUpdate(_: *WorldClient, _: i32, _: i32, _: i32, _: i32, _: i32) void {}

/// java: WorldClient.TickUpdates(Z)Z
pub fn TickUpdates(_: *WorldClient, _: bool) bool {
    return false;
}

/// java: WorldClient.doPreChunk(IIZ)V
pub fn doPreChunk(self: *WorldClient, x: i32, z: i32, load: bool) anyerror!void {
    const provider = self.field_20915_c.?;
    if (load) {
        _ = try provider.prepareChunk(self.base.gpa, x, z);
    } else {
        try provider.func_539_c(x, z);
    }

    if (!load) {
        self.base.markBlocksDirty(x *% 16, 0, z *% 16, x *% 16 +% 15, 128, z *% 16 +% 15);
    }
}

/// java: WorldClient.entityJoinedWorld(LEntity;)Z
pub fn entityJoinedWorld(self: *WorldClient, entity: *Entity) bool {
    const var2 = self.base.superEntityJoinedWorld(entity);
    _ = self.field_20914_e.add(self.base.gpa, entity) catch @panic("OOM");
    if (!var2) {
        _ = self.field_1053_f.add(self.base.gpa, entity) catch @panic("OOM");
    }

    return var2;
}

/// java: WorldClient.setEntityDead(LEntity;)V
pub fn setEntityDead(self: *WorldClient, entity: *Entity) void {
    self.base.superSetEntityDead(entity);
    _ = self.field_20914_e.remove(self.base.gpa, entity);
}

/// java: WorldClient.obtainEntitySkin(LEntity;)V
pub fn obtainEntitySkin(self: *WorldClient, entity: *Entity) void {
    oop.super(WorldClient, "obtainEntitySkin", self, .{entity});
    if (self.field_1053_f.contains(entity)) {
        _ = self.field_1053_f.remove(self.base.gpa, entity);
    }
}

/// java: WorldClient.releaseEntitySkin(LEntity;)V
pub fn releaseEntitySkin(self: *WorldClient, entity: *Entity) void {
    oop.super(WorldClient, "releaseEntitySkin", self, .{entity});
    if (self.field_20914_e.contains(entity)) {
        _ = self.field_1053_f.add(self.base.gpa, entity) catch @panic("OOM");
    }
}

/// java: WorldClient.func_712_a(ILEntity;)V
pub fn func_712_a(self: *WorldClient, id: i32, entity: *Entity) void {
    if (self.func_709_b(id)) |var3| {
        self.setEntityDead(var3);
    }

    // The set keeps the hash of the old id (b1.7.3).
    _ = self.field_20914_e.add(self.base.gpa, entity) catch @panic("OOM");
    entity.entity_id = id;
    if (!self.entityJoinedWorld(entity)) {
        _ = self.field_1053_f.add(self.base.gpa, entity) catch @panic("OOM");
    }

    self.field_1055_d.addKey(self.base.gpa, id, entity) catch @panic("OOM");
}

fn asEntity(value: MCHash.Value) ?*Entity {
    return if (value) |v| @ptrCast(@alignCast(v)) else null;
}

/// java: WorldClient.func_709_b(I)LEntity;
pub fn func_709_b(self: *WorldClient, id: i32) ?*Entity {
    return asEntity(self.field_1055_d.lookup(id));
}

/// java: WorldClient.removeEntityFromWorld(I)LEntity;
pub fn removeEntityFromWorld(self: *WorldClient, id: i32) ?*Entity {
    // `removeObject`, but the entry has to be freed here.
    var var2: ?*Entity = null;
    if (self.field_1055_d.removeEntry(id)) |removed| {
        var2 = asEntity(removed.value_entry);
        self.base.gpa.destroy(removed);
    }
    if (var2) |entity| {
        _ = self.field_20914_e.remove(self.base.gpa, entity);
        self.setEntityDead(entity);
    }

    return var2;
}

fn record(self: *WorldClient, x: i32, y: i32, z: i32, id: i32, meta: i32) void {
    self.field_1057_z.append(self.base.gpa, .init(self, x, y, z, id, meta)) catch @panic("OOM");
}

/// java: WorldClient.setBlockMetadata(IIII)Z
pub fn setBlockMetadata(self: *WorldClient, x: i32, y: i32, z: i32, meta: i32) bool {
    const var5 = self.base.getBlockId(x, y, z);
    const var6 = self.base.getBlockMetadata(x, y, z);
    if (self.base.superSetBlockMetadata(x, y, z, meta)) {
        self.record(x, y, z, var5, var6);
        return true;
    } else {
        return false;
    }
}

/// java: WorldClient.setBlockAndMetadata(IIIII)Z
pub fn setBlockAndMetadata(self: *WorldClient, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
    const var6 = self.base.getBlockId(x, y, z);
    const var7 = self.base.getBlockMetadata(x, y, z);
    if (self.base.superSetBlockAndMetadata(x, y, z, id, meta)) {
        self.record(x, y, z, var6, var7);
        return true;
    } else {
        return false;
    }
}

/// java: WorldClient.setBlock(IIII)Z
pub fn setBlock(self: *WorldClient, x: i32, y: i32, z: i32, id: i32) bool {
    const var5 = self.base.getBlockId(x, y, z);
    const var6 = self.base.getBlockMetadata(x, y, z);
    if (self.base.superSetBlock(x, y, z, id)) {
        self.record(x, y, z, var5, var6);
        return true;
    } else {
        return false;
    }
}

/// java: WorldClient.func_714_c(IIIII)Z
pub fn func_714_c(self: *WorldClient, x: i32, y: i32, z: i32, id: i32, meta: i32) bool {
    self.func_711_c(x, y, z, x, y, z);
    if (self.base.superSetBlockAndMetadata(x, y, z, id, meta)) {
        self.base.notifyBlockChange(x, y, z, id);
        return true;
    } else {
        return false;
    }
}

/// java: WorldClient.sendQuittingDisconnectingPacket()V
pub fn sendQuittingDisconnectingPacket(self: *WorldClient) void {
    const packet = Packet255KickDisconnect.initReason(self.base.gpa, "Quitting") catch @panic("OOM");
    self.send_queue.func_28117_a(self.send_queue, &packet.base);
}

/// java: WorldClient.updateWeather()V
pub fn updateWeather(self: *WorldClient) void {
    const world = &self.base;
    if (world.worldProvider().has_no_sky) return;
    if (world.field_27168_f > 0) world.field_27168_f -= 1;

    world.prev_raining_strength = world.raining_strength;
    world.raining_strength = World.stepStrength(world.raining_strength, world.worldInfo().getRaining());
    world.prev_thundering_strength = world.thundering_strength;
    world.thundering_strength = World.stepStrength(world.thundering_strength, world.worldInfo().getThundering());
}
