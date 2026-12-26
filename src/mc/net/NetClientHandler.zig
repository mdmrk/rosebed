const std = @import("std");

const java = @import("java");
const oop = java.oop;
const int = java.int;

const Blocks = @import("../block/Blocks.zig");
const TileEntityDispenser = @import("../block/TileEntityDispenser.zig");
const TileEntityFurnace = @import("../block/TileEntityFurnace.zig");
const TileEntitySign = @import("../block/TileEntitySign.zig");
const GuiConnectFailed = @import("../client/GuiConnectFailed.zig");
const Minecraft = @import("../client/Minecraft.zig");
const PlayerControllerMP = @import("../client/PlayerControllerMP.zig");
const Entity = @import("../entity/Entity.zig");
const EntityArrow = @import("../entity/EntityArrow.zig");
const EntityBoat = @import("../entity/EntityBoat.zig");
const EntityEgg = @import("../entity/EntityEgg.zig");
const EntityFallingSand = @import("../entity/EntityFallingSand.zig");
const EntityFireball = @import("../entity/EntityFireball.zig");
const EntityFish = @import("../entity/EntityFish.zig");
const EntityItem = @import("../entity/EntityItem.zig");
const EntityLightningBolt = @import("../entity/EntityLightningBolt.zig");
const EntityList = @import("../entity/EntityList.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityMinecart = @import("../entity/EntityMinecart.zig");
const EntityPainting = @import("../entity/EntityPainting.zig");
const EntityOtherPlayerMP = @import("../entity/EntityOtherPlayerMP.zig");
const EntityPickupFX = @import("../entity/EntityPickupFX.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const EntityPlayerSP = @import("../entity/EntityPlayerSP.zig");
const EntityClientPlayerMP = @import("../entity/EntityClientPlayerMP.zig");
const EntitySnowball = @import("../entity/EntitySnowball.zig");
const EntityTNTPrimed = @import("../entity/EntityTNTPrimed.zig");
const Container = @import("../item/Container.zig");
const IInventory = @import("../item/IInventory.zig");
const InventoryBasic = @import("../item/InventoryBasic.zig");
const Item = @import("../item/Item.zig");
const ItemMap = @import("../item/ItemMap.zig");
const Items = @import("../item/Items.zig");
const ItemStack = @import("../item/ItemStack.zig");
const MapStorage = @import("../mapdata/MapStorage.zig");
const StatBase = @import("../stats/StatBase.zig");
const StatList = @import("../stats/StatList.zig");
const ChunkCoordinates = @import("../util/ChunkCoordinates.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Chunk = @import("../world/Chunk.zig");
const Explosion = @import("../world/Explosion.zig");
const World = @import("../world/World.zig");
const WorldClient = @import("../world/WorldClient.zig");
const NetHandler = @import("NetHandler.zig");
const NetworkManager = @import("NetworkManager.zig");
const Packet = @import("Packet.zig");
const Packet100OpenWindow = @import("Packet100OpenWindow.zig");
const Packet101CloseWindow = @import("Packet101CloseWindow.zig");
const Packet103SetSlot = @import("Packet103SetSlot.zig");
const Packet104WindowItems = @import("Packet104WindowItems.zig");
const Packet105UpdateProgressbar = @import("Packet105UpdateProgressbar.zig");
const Packet106Transaction = @import("Packet106Transaction.zig");
const Packet10Flying = @import("Packet10Flying.zig");
const Packet130UpdateSign = @import("Packet130UpdateSign.zig");
const Packet131MapData = @import("Packet131MapData.zig");
const Packet17Sleep = @import("Packet17Sleep.zig");
const Packet18Animation = @import("Packet18Animation.zig");
const Packet1Login = @import("Packet1Login.zig");
const Packet200Statistic = @import("Packet200Statistic.zig");
const Packet20NamedEntitySpawn = @import("Packet20NamedEntitySpawn.zig");
const Packet21PickupSpawn = @import("Packet21PickupSpawn.zig");
const Packet22Collect = @import("Packet22Collect.zig");
const Packet23VehicleSpawn = @import("Packet23VehicleSpawn.zig");
const Packet24MobSpawn = @import("Packet24MobSpawn.zig");
const Packet255KickDisconnect = @import("Packet255KickDisconnect.zig");
const Packet25EntityPainting = @import("Packet25EntityPainting.zig");
const Packet28EntityVelocity = @import("Packet28EntityVelocity.zig");
const Packet29DestroyEntity = @import("Packet29DestroyEntity.zig");
const Packet2Handshake = @import("Packet2Handshake.zig");
const Packet30Entity = @import("Packet30Entity.zig");
const Packet34EntityTeleport = @import("Packet34EntityTeleport.zig");
const Packet38EntityStatus = @import("Packet38EntityStatus.zig");
const Packet39AttachEntity = @import("Packet39AttachEntity.zig");
const Packet3Chat = @import("Packet3Chat.zig");
const Packet40EntityMetadata = @import("Packet40EntityMetadata.zig");
const Packet4UpdateTime = @import("Packet4UpdateTime.zig");
const Packet50PreChunk = @import("Packet50PreChunk.zig");
const Packet51MapChunk = @import("Packet51MapChunk.zig");
const Packet52MultiBlockChange = @import("Packet52MultiBlockChange.zig");
const Packet53BlockChange = @import("Packet53BlockChange.zig");
const Packet54PlayNoteBlock = @import("Packet54PlayNoteBlock.zig");
const Packet5PlayerInventory = @import("Packet5PlayerInventory.zig");
const Packet60Explosion = @import("Packet60Explosion.zig");
const Packet61DoorChange = @import("Packet61DoorChange.zig");
const Packet6SpawnPosition = @import("Packet6SpawnPosition.zig");
const Packet70Bed = @import("Packet70Bed.zig");
const Packet71Weather = @import("Packet71Weather.zig");
const Packet8UpdateHealth = @import("Packet8UpdateHealth.zig");
const Packet9Respawn = @import("Packet9Respawn.zig");

const NetClientHandler = @This();

/// What a Java subclass overrides (a test's).
pub const Overrides = struct {
    processReadPackets: *const fn (*NetClientHandler) anyerror!void,
    // Takes the reference to the packet.
    func_28117_a: *const fn (*NetClientHandler, *Packet) void,
    // Takes the reference to the packet.
    addToSendQueue: ?*const fn (*NetClientHandler, *Packet) void = null,
};

gpa: std.mem.Allocator,
io: std.Io,
disconnected: bool = false,
net_manager: *NetworkManager,
field_1209_a: ?[]const u8 = null,
mc: *Minecraft,
world_client: ?*WorldClient = null,
field_1210_g: bool = false,
field_28118_b: *MapStorage,
rand: java.Random,
overrides: ?*const Overrides = null,
/// The session check of minecraft.net, which is gone: returns the line it answered, or null if it said nothing.
join_server: *const fn (*NetClientHandler, []const u8) anyerror!?[]const u8 = joinServerGone,
// Java's exception from a packet handler leaves processReadPackets.
handler_error: ?anyerror = null,

pub fn joinServerGone(_: *NetClientHandler, _: []const u8) anyerror!?[]const u8 {
    return error.UnknownHostName;
}

fn create(gpa: std.mem.Allocator, io: std.Io, mc: *Minecraft) !*NetClientHandler {
    const self = try gpa.create(NetClientHandler);
    errdefer gpa.destroy(self);
    const storage = try gpa.create(MapStorage);
    storage.* = .init(gpa, io, null);
    self.* = .{ .gpa = gpa, .io = io, .mc = mc, .net_manager = undefined, .field_28118_b = storage, .rand = .initUnseeded() };
    return self;
}

fn destroyUnconnected(self: *NetClientHandler) void {
    const gpa = self.gpa;
    self.field_28118_b.deinit();
    gpa.destroy(self.field_28118_b);
    gpa.destroy(self);
}

/// java: NetClientHandler.<init>(LMinecraft;Ljava/lang/String;I)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, mc: *Minecraft, host: []const u8, port: i32) !*NetClientHandler {
    const self = try create(gpa, io, mc);
    errdefer self.destroyUnconnected();
    const port_number = std.math.cast(u16, port) orelse return error.IllegalArgument;
    const socket = if (std.Io.net.IpAddress.resolve(io, host, port_number)) |address|
        try address.connect(io, .{ .mode = .stream })
    else |_|
        try (try std.Io.net.HostName.init(host)).connect(io, port_number, .{ .mode = .stream });
    errdefer socket.close(io);
    self.net_manager = try NetworkManager.init(gpa, io, socket, self.netHandler());
    return self;
}

/// A handler over two streams, with no socket and no threads.
pub fn initStreams(gpa: std.mem.Allocator, io: std.Io, mc: *Minecraft, in: *std.Io.Reader, out: *std.Io.Writer) !*NetClientHandler {
    const self = try create(gpa, io, mc);
    errdefer self.destroyUnconnected();
    self.net_manager = try NetworkManager.initStreams(gpa, io, in, out, self.netHandler());
    return self;
}

pub fn deinit(self: *NetClientHandler) void {
    self.net_manager.deinit();
    self.destroyUnconnected();
}

pub fn netHandler(self: *NetClientHandler) NetHandler {
    const gen = struct {
        fn from(p: *anyopaque) *NetClientHandler {
            return @ptrCast(@alignCast(p));
        }
        // What a packet cannot do without. A server can speak before the login, or go on after a goodbye:
        // Java then stops at a NullPointerException.
        const Needs = enum { nothing, client, player };
        // After an exception Java reads no further packet.
        fn on(comptime name: []const u8, comptime P: type, comptime needs: Needs) *const fn (*anyopaque, *P) void {
            return struct {
                fn call(p: *anyopaque, packet: *P) void {
                    const s = from(p);
                    if (s.handler_error != null) return;
                    if (needs != .nothing and s.world_client == null or needs == .player and s.mc.the_player == null) {
                        s.handler_error = error.NullPointer;
                        return;
                    }
                    @field(NetClientHandler, name)(s, packet) catch |e| {
                        s.handler_error = e;
                    };
                }
            }.call;
        }
        fn isServer(p: *anyopaque) bool {
            return from(p).isServerHandler();
        }
        fn errorMessage(p: *anyopaque, reason: []const u8, args: []const []const u8) void {
            const s = from(p);
            s.handleErrorMessage(reason, args) catch |e| {
                s.handler_error = e;
            };
        }
        const vtable: NetHandler.VTable = .{
            .isServerHandler = isServer,
            .handleErrorMessage = errorMessage,
            .handleLogin = on("handleLogin", Packet1Login, .nothing),
            .handlePickupSpawn = on("handlePickupSpawn", Packet21PickupSpawn, .client),
            .handleVehicleSpawn = on("handleVehicleSpawn", Packet23VehicleSpawn, .client),
            .handleWeather = on("handleWeather", Packet71Weather, .client),
            .handlePainting = on("func_21146_a", Packet25EntityPainting, .client),
            .handleEntityVelocity = on("func_6498_a", Packet28EntityVelocity, .player),
            .handleEntityMetadata = on("func_21148_a", Packet40EntityMetadata, .player),
            .handleNamedEntitySpawn = on("handleNamedEntitySpawn", Packet20NamedEntitySpawn, .player),
            .handleEntityTeleport = on("handleEntityTeleport", Packet34EntityTeleport, .player),
            .handleEntity = on("handleEntity", Packet30Entity, .player),
            .handleDestroyEntity = on("handleDestroyEntity", Packet29DestroyEntity, .client),
            .handleFlying = on("handleFlying", Packet10Flying, .player),
            .handlePreChunk = on("handlePreChunk", Packet50PreChunk, .client),
            .handleMultiBlockChange = on("handleMultiBlockChange", Packet52MultiBlockChange, .client),
            .handleMapChunk = on("handleMapChunk", Packet51MapChunk, .client),
            .handleBlockChange = on("handleBlockChange", Packet53BlockChange, .client),
            .handleKickDisconnect = on("handleKickDisconnect", Packet255KickDisconnect, .nothing),
            .handleCollect = on("handleCollect", Packet22Collect, .player),
            .handleChat = on("handleChat", Packet3Chat, .nothing),
            .handleArmAnimation = on("handleArmAnimation", Packet18Animation, .player),
            .handleSleep = on("func_22186_a", Packet17Sleep, .player),
            .handleHandshake = on("handleHandshake", Packet2Handshake, .nothing),
            .handleMobSpawn = on("handleMobSpawn", Packet24MobSpawn, .client),
            .handleUpdateTime = on("handleUpdateTime", Packet4UpdateTime, .player),
            .handleSpawnPosition = on("handleSpawnPosition", Packet6SpawnPosition, .player),
            .handleAttachEntity = on("func_6497_a", Packet39AttachEntity, .player),
            .handleEntityStatus = on("func_9447_a", Packet38EntityStatus, .player),
            .handleHealth = on("handleHealth", Packet8UpdateHealth, .player),
            .handleRespawn = on("func_9448_a", Packet9Respawn, .player),
            .handleExplosion = on("func_12245_a", Packet60Explosion, .player),
            .handleOpenWindow = on("func_20087_a", Packet100OpenWindow, .nothing),
            .handleSetSlot = on("func_20088_a", Packet103SetSlot, .player),
            .handleTransaction = on("func_20089_a", Packet106Transaction, .player),
            .handleWindowItems = on("func_20094_a", Packet104WindowItems, .player),
            .handleSignUpdate = on("handleSignUpdate", Packet130UpdateSign, .player),
            .handleUpdateProgressbar = on("func_20090_a", Packet105UpdateProgressbar, .player),
            .handlePlayerInventory = on("handlePlayerInventory", Packet5PlayerInventory, .player),
            .handleCloseWindow = on("func_20092_a", Packet101CloseWindow, .player),
            .handleNotePlay = on("handleNotePlay", Packet54PlayNoteBlock, .player),
            .handleBed = on("func_25118_a", Packet70Bed, .nothing),
            .handleMapData = on("func_28116_a", Packet131MapData, .nothing),
            .handleDoorChange = on("func_28115_a", Packet61DoorChange, .player),
            .handleStatistic = on("func_27245_a", Packet200Statistic, .player),
        };
    };
    return .{ .ptr = self, .vtable = &gen.vtable };
}

fn player(self: *NetClientHandler) *EntityPlayer {
    return self.mc.the_player.?;
}

// For what needs the player only on some of its ways: see `Needs`.
fn needPlayer(self: *NetClientHandler) error{NullPointer}!void {
    if (self.mc.the_player == null) return error.NullPointer;
}

fn needSlot(container: *const Container, slot: i32) error{IndexOutOfBounds}!void {
    if (slot < 0 or slot >= container.slots.items.len) return error.IndexOutOfBounds;
}

fn client(self: *NetClientHandler) *WorldClient {
    return self.world_client.?;
}

fn asEntity(value: anytype) *Entity {
    return oop.cast(Entity, value);
}

// `(double)pixels / 32.0D`.
fn fromPixels(value: i32) f64 {
    return @as(f64, @floatFromInt(value)) / 32.0;
}

// `(float)(angle * 360) / 256.0F`.
fn fromAngle(value: i8) f32 {
    return @as(f32, @floatFromInt(@as(i32, value) *% 360)) / 256.0;
}

fn fromVelocity(value: i32) f64 {
    return @as(f64, @floatFromInt(value)) / 8000.0;
}

fn heapStack(self: *NetClientHandler, value: ItemStack) !*ItemStack {
    const stack = try self.gpa.create(ItemStack);
    stack.* = value;
    return stack;
}

fn castPlayer(entity: *Entity) error{ClassCast}!*EntityPlayer {
    if (!oop.instanceOf(EntityPlayer, entity)) return error.ClassCast;
    return oop.cast(EntityPlayer, entity);
}

/// java: NetClientHandler.processReadPackets()V
pub fn processReadPackets(self: *NetClientHandler) anyerror!void {
    if (self.overrides) |o| return o.processReadPackets(self);
    if (!self.disconnected) {
        self.net_manager.processReadPackets();
    }

    self.net_manager.wakeThreads();
    if (self.handler_error) |e| {
        self.handler_error = null;
        return e;
    }
}

// Java's `new GuiDownloadTerrain(this)`, which the game keeps.
fn showDownloadTerrain(self: *NetClientHandler) !void {
    if (self.mc.download_terrain) |*old| old.deinit(self.mc.gpa);
    self.mc.download_terrain = .init(self);
    try self.mc.displayGuiScreen(&self.mc.download_terrain.?.base);
}

/// java: NetClientHandler.handleLogin(LPacket1Login;)V
pub fn handleLogin(self: *NetClientHandler, packet: *Packet1Login) !void {
    const controller = try self.gpa.create(PlayerControllerMP);
    controller.* = .init(self.mc, self);
    self.mc.player_controller = &controller.base;
    try self.mc.stat_file_writer.readStat(StatList.joinMultiplayerStat.?, 1);
    self.world_client = try WorldClient.init(self.gpa, self.io, self, packet.map_seed, packet.dimension);
    self.client().base.multiplayer_world = true;
    try self.mc.changeWorld1(&self.client().base);
    self.player().dimension = packet.dimension;
    try self.showDownloadTerrain();
    asEntity(self.player()).entity_id = packet.protocol_version;
}

/// java: NetClientHandler.handlePickupSpawn(LPacket21PickupSpawn;)V
pub fn handlePickupSpawn(self: *NetClientHandler, packet: *Packet21PickupSpawn) !void {
    const x = fromPixels(packet.x_position);
    const y = fromPixels(packet.y_position);
    const z = fromPixels(packet.z_position);
    const item = EntityItem.create(&self.client().base, x, y, z, .init(packet.item_id, packet.count, packet.item_damage));
    const entity = asEntity(item);
    entity.motion_x = @as(f64, @floatFromInt(packet.rotation)) / 128.0;
    entity.motion_y = @as(f64, @floatFromInt(packet.pitch)) / 128.0;
    entity.motion_z = @as(f64, @floatFromInt(packet.roll)) / 128.0;
    entity.server_pos_x = packet.x_position;
    entity.server_pos_y = packet.y_position;
    entity.server_pos_z = packet.z_position;
    self.client().func_712_a(packet.entity_id, entity);
}

/// java: NetClientHandler.handleVehicleSpawn(LPacket23VehicleSpawn;)V
pub fn handleVehicleSpawn(self: *NetClientHandler, packet: *Packet23VehicleSpawn) !void {
    const x = fromPixels(packet.x_position);
    const y = fromPixels(packet.y_position);
    const z = fromPixels(packet.z_position);
    const world = &self.client().base;
    var made: ?*Entity = null;
    if (packet.type == 10) made = asEntity(EntityMinecart.init(world, x, y, z, 0));
    if (packet.type == 11) made = asEntity(EntityMinecart.init(world, x, y, z, 1));
    if (packet.type == 12) made = asEntity(EntityMinecart.init(world, x, y, z, 2));
    if (packet.type == 90) made = asEntity(EntityFish.initAt(world, x, y, z));
    if (packet.type == 60) made = asEntity(EntityArrow.initAt(world, x, y, z));
    if (packet.type == 61) made = asEntity(EntitySnowball.initAt(world, x, y, z));
    if (packet.type == 63) {
        made = asEntity(EntityFireball.initAt(world, x, y, z, fromVelocity(packet.field_28047_e), fromVelocity(packet.field_28046_f), fromVelocity(packet.field_28045_g)));
        packet.field_28044_i = 0;
    }
    if (packet.type == 62) made = asEntity(EntityEgg.initAt(world, x, y, z));
    if (packet.type == 1) made = asEntity(EntityBoat.init(world, x, y, z));
    if (packet.type == 50) made = asEntity(EntityTNTPrimed.initAt(world, x, y, z));
    if (packet.type == 70) made = asEntity(EntityFallingSand.create(world, x, y, z, Blocks.id.sand));
    if (packet.type == 71) made = asEntity(EntityFallingSand.create(world, x, y, z, Blocks.id.gravel));

    const entity = made orelse return;
    entity.server_pos_x = packet.x_position;
    entity.server_pos_y = packet.y_position;
    entity.server_pos_z = packet.z_position;
    entity.rotation_yaw = 0.0;
    entity.rotation_pitch = 0.0;
    entity.entity_id = packet.entity_id;
    self.client().func_712_a(packet.entity_id, entity);
    if (packet.field_28044_i > 0) {
        if (packet.type == 60) {
            try self.needPlayer();
            if (self.getEntityByID(packet.field_28044_i)) |shooter| {
                if (oop.instanceOf(EntityLiving, shooter)) {
                    oop.cast(EntityArrow, entity).owner = oop.cast(EntityLiving, shooter);
                }
            }
        }

        oop.virtual(Entity, "setVelocity", entity, .{ fromVelocity(packet.field_28047_e), fromVelocity(packet.field_28046_f), fromVelocity(packet.field_28045_g) });
    }
}

/// java: NetClientHandler.handleWeather(LPacket71Weather;)V
pub fn handleWeather(self: *NetClientHandler, packet: *Packet71Weather) !void {
    const x = fromPixels(packet.field_27053_b);
    const y = fromPixels(packet.field_27057_c);
    const z = fromPixels(packet.field_27056_d);
    var made: ?*Entity = null;
    if (packet.field_27055_e == 1) made = asEntity(EntityLightningBolt.init(&self.client().base, x, y, z));

    const entity = made orelse return;
    entity.server_pos_x = packet.field_27053_b;
    entity.server_pos_y = packet.field_27057_c;
    entity.server_pos_z = packet.field_27056_d;
    entity.rotation_yaw = 0.0;
    entity.rotation_pitch = 0.0;
    entity.entity_id = packet.field_27054_a;
    _ = self.client().base.addWeatherEffect(entity);
}

/// java: NetClientHandler.func_21146_a(LPacket25EntityPainting;)V
pub fn func_21146_a(self: *NetClientHandler, packet: *Packet25EntityPainting) !void {
    const painting = EntityPainting.initMotive(&self.client().base, packet.x_position, packet.y_position, packet.z_position, packet.direction, packet.title.?);
    self.client().func_712_a(packet.entity_id, asEntity(painting));
}

/// java: NetClientHandler.func_6498_a(LPacket28EntityVelocity;)V
pub fn func_6498_a(self: *NetClientHandler, packet: *Packet28EntityVelocity) !void {
    if (self.getEntityByID(packet.entity_id)) |entity| {
        oop.virtual(Entity, "setVelocity", entity, .{ fromVelocity(packet.motion_x), fromVelocity(packet.motion_y), fromVelocity(packet.motion_z) });
    }
}

/// java: NetClientHandler.func_21148_a(LPacket40EntityMetadata;)V
pub fn func_21148_a(self: *NetClientHandler, packet: *Packet40EntityMetadata) !void {
    const found = self.getEntityByID(packet.entity_id);
    if (found) |entity| {
        if (packet.func_21047_b()) |list| try entity.getDataWatcher().updateWatchedObjectsFromList(entity.gpa, list);
    }
}

/// java: NetClientHandler.handleNamedEntitySpawn(LPacket20NamedEntitySpawn;)V
pub fn handleNamedEntitySpawn(self: *NetClientHandler, packet: *Packet20NamedEntitySpawn) !void {
    const x = fromPixels(packet.x_position);
    const y = fromPixels(packet.y_position);
    const z = fromPixels(packet.z_position);
    const yaw = fromAngle(packet.rotation);
    const pitch = fromAngle(packet.pitch);
    const other = try EntityOtherPlayerMP.init(self.mc.the_world.?, packet.name.?);
    const entity = asEntity(other);

    entity.server_pos_x = packet.x_position;
    entity.last_tick_pos_x = @floatFromInt(packet.x_position);
    entity.prev_pos_x = entity.last_tick_pos_x;
    entity.server_pos_y = packet.y_position;
    entity.last_tick_pos_y = @floatFromInt(packet.y_position);
    entity.prev_pos_y = entity.last_tick_pos_y;
    entity.server_pos_z = packet.z_position;
    entity.last_tick_pos_z = @floatFromInt(packet.z_position);
    entity.prev_pos_z = entity.last_tick_pos_z;
    const held = packet.current_item;
    const slot: usize = @intCast(other.base.inventory.current_item);
    if (held == 0) {
        other.base.inventory.main_inventory[slot] = null;
    } else {
        other.base.inventory.main_inventory[slot] = try self.heapStack(.init(held, 1, 0));
    }

    oop.virtual(Entity, "setPositionAndRotation", entity, .{ x, y, z, yaw, pitch });
    self.client().func_712_a(packet.entity_id, entity);
}

/// java: NetClientHandler.handleEntityTeleport(LPacket34EntityTeleport;)V
pub fn handleEntityTeleport(self: *NetClientHandler, packet: *Packet34EntityTeleport) !void {
    const entity = self.getEntityByID(packet.entity_id) orelse return;
    entity.server_pos_x = packet.x_position;
    entity.server_pos_y = packet.y_position;
    entity.server_pos_z = packet.z_position;
    const x = fromPixels(entity.server_pos_x);
    const y = fromPixels(entity.server_pos_y) + 1.0 / 64.0;
    const z = fromPixels(entity.server_pos_z);
    const yaw = fromAngle(packet.yaw);
    const pitch = fromAngle(packet.pitch);
    oop.virtual(Entity, "setPositionAndRotation2", entity, .{ x, y, z, yaw, pitch, 3 });
}

/// java: NetClientHandler.handleEntity(LPacket30Entity;)V
pub fn handleEntity(self: *NetClientHandler, packet: *Packet30Entity) !void {
    const entity = self.getEntityByID(packet.entity_id) orelse return;
    entity.server_pos_x +%= packet.x_position;
    entity.server_pos_y +%= packet.y_position;
    entity.server_pos_z +%= packet.z_position;
    const x = fromPixels(entity.server_pos_x);
    const y = fromPixels(entity.server_pos_y);
    const z = fromPixels(entity.server_pos_z);
    const yaw = if (packet.rotating) fromAngle(packet.yaw) else entity.rotation_yaw;
    const pitch = if (packet.rotating) fromAngle(packet.pitch) else entity.rotation_pitch;
    oop.virtual(Entity, "setPositionAndRotation2", entity, .{ x, y, z, yaw, pitch, 3 });
}

/// java: NetClientHandler.handleDestroyEntity(LPacket29DestroyEntity;)V
pub fn handleDestroyEntity(self: *NetClientHandler, packet: *Packet29DestroyEntity) !void {
    _ = self.client().removeEntityFromWorld(packet.entity_id);
}

/// java: NetClientHandler.handleFlying(LPacket10Flying;)V
pub fn handleFlying(self: *NetClientHandler, packet: *Packet10Flying) !void {
    const entity = asEntity(self.player());
    var x = entity.pos_x;
    var y = entity.pos_y;
    var z = entity.pos_z;
    var yaw = entity.rotation_yaw;
    var pitch = entity.rotation_pitch;
    if (packet.moving) {
        x = packet.x_position;
        y = packet.y_position;
        z = packet.z_position;
    }

    if (packet.rotating) {
        yaw = packet.yaw;
        pitch = packet.pitch;
    }

    entity.y_size = 0.0;
    entity.motion_z = 0.0;
    entity.motion_y = 0.0;
    entity.motion_x = 0.0;
    oop.virtual(Entity, "setPositionAndRotation", entity, .{ x, y, z, yaw, pitch });
    packet.x_position = entity.pos_x;
    packet.y_position = entity.bounding_box.min_y;
    packet.z_position = entity.pos_z;
    packet.stance = entity.pos_y;
    try self.net_manager.addToSendQueue(&packet.base);
    if (!self.field_1210_g) {
        const current = asEntity(self.player());
        current.prev_pos_x = current.pos_x;
        current.prev_pos_y = current.pos_y;
        current.prev_pos_z = current.pos_z;
        self.field_1210_g = true;
        try self.mc.displayGuiScreen(null);
    }
}

/// java: NetClientHandler.handlePreChunk(LPacket50PreChunk;)V
pub fn handlePreChunk(self: *NetClientHandler, packet: *Packet50PreChunk) !void {
    try self.client().doPreChunk(packet.x_position, packet.y_position, packet.mode);
}

/// java: NetClientHandler.handleMultiBlockChange(LPacket52MultiBlockChange;)V
pub fn handleMultiBlockChange(self: *NetClientHandler, packet: *Packet52MultiBlockChange) !void {
    const chunk = self.client().base.getChunkFromChunkCoords(packet.x_position, packet.z_position);
    const base_x = packet.x_position *% 16;
    const base_z = packet.z_position *% 16;

    var i: i32 = 0;
    while (i < packet.size) : (i += 1) {
        const n: usize = @intCast(i);
        const coordinate: i32 = packet.coordinate_array.?[n];
        const id = @as(i32, packet.type_array.?[n]) & 255;
        const meta: i32 = packet.metadata_array.?[n];
        const x = (coordinate >> 12) & 15;
        const z = (coordinate >> 8) & 15;
        const y = coordinate & 255;
        _ = oop.virtual(Chunk, "setBlockIDWithMetadata", chunk, .{ x, y, z, id, meta });
        self.client().func_711_c(x +% base_x, y, z +% base_z, x +% base_x, y, z +% base_z);
        self.client().base.markBlocksDirty(x +% base_x, y, z +% base_z, x +% base_x, y, z +% base_z);
    }
}

/// java: NetClientHandler.handleMapChunk(LPacket51MapChunk;)V
pub fn handleMapChunk(self: *NetClientHandler, packet: *Packet51MapChunk) !void {
    self.client().func_711_c(packet.x_position, packet.y_position, packet.z_position, packet.x_position +% packet.x_size -% 1, packet.y_position +% packet.y_size -% 1, packet.z_position +% packet.z_size -% 1);
    self.client().base.setChunkData(packet.x_position, packet.y_position, packet.z_position, packet.x_size, packet.y_size, packet.z_size, packet.chunk.?);
}

/// java: NetClientHandler.handleBlockChange(LPacket53BlockChange;)V
pub fn handleBlockChange(self: *NetClientHandler, packet: *Packet53BlockChange) !void {
    _ = self.client().func_714_c(packet.x_position, packet.y_position, packet.z_position, packet.type, packet.metadata);
}

fn showConnectFailed(self: *NetClientHandler, title: []const u8, reason: []const u8, args: []const []const u8) !void {
    const values = try self.gpa.alloc(java.Format.Arg, args.len);
    defer self.gpa.free(values);
    for (values, args) |*value, arg| value.* = .{ .string = arg };
    const screen = try GuiConnectFailed.init(self.mc.gpa, title, reason, values);
    if (self.mc.connect_failed) |*old| old.deinit(self.mc.gpa);
    self.mc.connect_failed = screen;
    try self.mc.displayGuiScreen(&self.mc.connect_failed.?.base);
}

/// java: NetClientHandler.handleKickDisconnect(LPacket255KickDisconnect;)V
pub fn handleKickDisconnect(self: *NetClientHandler, packet: *Packet255KickDisconnect) !void {
    self.net_manager.networkShutdown("disconnect.kicked", &.{});
    self.disconnected = true;
    try self.mc.changeWorld1(null);
    try self.showConnectFailed("disconnect.disconnected", "disconnect.genericReason", &.{packet.reason orelse "null"});
}

/// java: NetClientHandler.handleErrorMessage(Ljava/lang/String;[Ljava/lang/Object;)V
pub fn handleErrorMessage(self: *NetClientHandler, reason: []const u8, args: []const []const u8) !void {
    if (!self.disconnected) {
        self.disconnected = true;
        try self.mc.changeWorld1(null);
        try self.showConnectFailed("disconnect.lost", reason, args);
    }
}

/// java: NetClientHandler.func_28117_a(LPacket;)V
/// Takes the reference to the packet.
pub fn func_28117_a(self: *NetClientHandler, packet: *Packet) void {
    if (self.overrides) |o| return o.func_28117_a(self, packet);
    defer packet.release();
    if (!self.disconnected) {
        self.net_manager.addToSendQueue(packet) catch @panic("OOM");
        self.net_manager.func_28142_c() catch @panic("unable to create native thread");
    }
}

/// java: NetClientHandler.addToSendQueue(LPacket;)V
/// Takes the reference to the packet.
pub fn addToSendQueue(self: *NetClientHandler, packet: *Packet) void {
    if (self.overrides) |o| if (o.addToSendQueue) |add| return add(self, packet);
    defer packet.release();
    if (!self.disconnected) {
        self.net_manager.addToSendQueue(packet) catch @panic("OOM");
    }
}

/// java: NetClientHandler.handleCollect(LPacket22Collect;)V
pub fn handleCollect(self: *NetClientHandler, packet: *Packet22Collect) !void {
    const collected = self.getEntityByID(packet.collected_entity_id);
    var collector: *Entity = undefined;
    if (self.getEntityByID(packet.collector_entity_id)) |found| {
        if (!oop.instanceOf(EntityLiving, found)) return error.ClassCast;
        collector = found;
    } else {
        collector = asEntity(self.player());
    }

    if (collected) |entity| {
        const first = self.rand.nextFloat();
        const second = self.rand.nextFloat();
        self.client().base.playSoundAtEntity(entity, "random.pop", 0.2, ((first - second) * 0.7 + 1.0) * 2.0);
        self.mc.effect_renderer.addEffect(EntityPickupFX.init(self.mc.the_world.?, entity, collector, -0.5).base.handle());
        _ = self.client().removeEntityFromWorld(packet.collected_entity_id);
    }
}

/// java: NetClientHandler.handleChat(LPacket3Chat;)V
pub fn handleChat(self: *NetClientHandler, packet: *Packet3Chat) !void {
    self.mc.ingame_gui.addChatMessage(packet.message.?);
}

/// java: NetClientHandler.handleArmAnimation(LPacket18Animation;)V
pub fn handleArmAnimation(self: *NetClientHandler, packet: *Packet18Animation) !void {
    const entity = self.getEntityByID(packet.entity_id) orelse return;
    if (packet.animate == 1) {
        oop.virtual(EntityPlayer, "swingItem", try castPlayer(entity), .{});
    } else if (packet.animate == 2) {
        oop.virtual(Entity, "performHurtAnimation", entity, .{});
    } else if (packet.animate == 3) {
        oop.virtual(EntityPlayer, "wakeUpPlayer", try castPlayer(entity), .{ false, false, false });
    } else if (packet.animate == 4) {
        // func_6420_o is empty in every client player class.
        _ = try castPlayer(entity);
    }
}

/// java: NetClientHandler.func_22186_a(LPacket17Sleep;)V
pub fn func_22186_a(self: *NetClientHandler, packet: *Packet17Sleep) !void {
    const entity = self.getEntityByID(packet.entity_id) orelse return;
    if (packet.sleep_type == 0) {
        _ = oop.virtual(EntityPlayer, "sleepInBedAt", try castPlayer(entity), .{ packet.x, packet.y, packet.z });
    }
}

/// java: NetClientHandler.handleHandshake(LPacket2Handshake;)V
pub fn handleHandshake(self: *NetClientHandler, packet: *Packet2Handshake) !void {
    const server_id = packet.username.?;
    if (std.mem.eql(u8, server_id, "-")) {
        const login = try Packet1Login.initClient(self.gpa, self.mc.session.?.username, 14);
        self.addToSendQueue(&login.base);
    } else {
        self.joinServer(server_id) catch |e| {
            std.log.scoped(.stack_trace).err("join server: {t}", .{e});
            const exception = switch (e) {
                error.UnknownHostName => "java.net.UnknownHostException: www.minecraft.net",
                error.NullPointer => "java.lang.NullPointerException",
                else => @errorName(e),
            };
            var buf: [128]u8 = undefined;
            const text = std.fmt.bufPrint(&buf, "Internal client error: {s}", .{exception}) catch "Internal client error";
            self.net_manager.networkShutdown("disconnect.genericReason", &.{text});
        };
    }
}

// The body of the `try` of handleHandshake.
fn joinServer(self: *NetClientHandler, server_id: []const u8) !void {
    const answer = try self.join_server(self, server_id) orelse return error.NullPointer;
    if (std.ascii.eqlIgnoreCase(answer, "ok")) {
        const login = try Packet1Login.initClient(self.gpa, self.mc.session.?.username, 14);
        self.addToSendQueue(&login.base);
    } else {
        self.net_manager.networkShutdown("disconnect.loginFailedInfo", &.{answer});
    }
}

/// java: NetClientHandler.disconnect()V
pub fn disconnect(self: *NetClientHandler) void {
    self.disconnected = true;
    self.net_manager.wakeThreads();
    self.net_manager.networkShutdown("disconnect.closed", &.{});
}

/// java: NetClientHandler.handleMobSpawn(LPacket24MobSpawn;)V
pub fn handleMobSpawn(self: *NetClientHandler, packet: *Packet24MobSpawn) !void {
    const x = fromPixels(packet.x_position);
    const y = fromPixels(packet.y_position);
    const z = fromPixels(packet.z_position);
    const yaw = fromAngle(packet.yaw);
    const pitch = fromAngle(packet.pitch);
    // After a goodbye Java makes it without a world and leaves it in the old one, where nothing ticks.
    const made = EntityList.createEntity(packet.type, self.mc.the_world orelse &self.client().base);
    if (made) |entity| {
        if (!oop.instanceOf(EntityLiving, entity)) return error.ClassCast;
    }
    const entity = made orelse return error.NullPointer;
    entity.server_pos_x = packet.x_position;
    entity.server_pos_y = packet.y_position;
    entity.server_pos_z = packet.z_position;
    entity.entity_id = packet.entity_id;
    oop.virtual(Entity, "setPositionAndRotation", entity, .{ x, y, z, yaw, pitch });
    oop.cast(EntityLiving, entity).is_multiplayer_entity = true;
    self.client().func_712_a(packet.entity_id, entity);
    if (packet.getMetadata()) |list| {
        try entity.getDataWatcher().updateWatchedObjectsFromList(entity.gpa, list);
    }
}

/// java: NetClientHandler.handleUpdateTime(LPacket4UpdateTime;)V
pub fn handleUpdateTime(self: *NetClientHandler, packet: *Packet4UpdateTime) !void {
    self.mc.the_world.?.setWorldTime(packet.time);
}

/// java: NetClientHandler.handleSpawnPosition(LPacket6SpawnPosition;)V
pub fn handleSpawnPosition(self: *NetClientHandler, packet: *Packet6SpawnPosition) !void {
    self.player().setPlayerSpawnCoordinate(ChunkCoordinates.init(packet.x_position, packet.y_position, packet.z_position));
    self.mc.the_world.?.worldInfo().setSpawn(packet.x_position, packet.y_position, packet.z_position);
}

/// java: NetClientHandler.func_6497_a(LPacket39AttachEntity;)V
pub fn func_6497_a(self: *NetClientHandler, packet: *Packet39AttachEntity) !void {
    var rider = self.getEntityByID(packet.entity_id);
    const vehicle = self.getEntityByID(packet.vehicle_entity_id);
    if (packet.entity_id == asEntity(self.player()).entity_id) {
        rider = asEntity(self.player());
    }

    if (rider) |entity| oop.virtual(Entity, "mountEntity", entity, .{vehicle});
}

/// java: NetClientHandler.func_9447_a(LPacket38EntityStatus;)V
pub fn func_9447_a(self: *NetClientHandler, packet: *Packet38EntityStatus) !void {
    if (self.getEntityByID(packet.entity_id)) |entity| {
        oop.virtual(Entity, "handleHealthUpdate", entity, .{packet.entity_status});
    }
}

/// java: NetClientHandler.getEntityByID(I)LEntity;
fn getEntityByID(self: *NetClientHandler, id: i32) ?*Entity {
    return if (id == asEntity(self.player()).entity_id) asEntity(self.player()) else self.client().func_709_b(id);
}

/// java: NetClientHandler.handleHealth(LPacket8UpdateHealth;)V
pub fn handleHealth(self: *NetClientHandler, packet: *Packet8UpdateHealth) !void {
    oop.virtual(EntityPlayerSP, "setHealth", oop.cast(EntityPlayerSP, self.player()), .{packet.health_mp});
}

/// java: NetClientHandler.func_9448_a(LPacket9Respawn;)V
pub fn func_9448_a(self: *NetClientHandler, packet: *Packet9Respawn) !void {
    if (packet.dimension != self.player().dimension) {
        self.field_1210_g = false;
        const seed = self.client().base.worldInfo().getRandomSeed();
        self.world_client = try WorldClient.init(self.gpa, self.io, self, seed, packet.dimension);
        self.client().base.multiplayer_world = true;
        try self.mc.changeWorld1(&self.client().base);
        self.player().dimension = packet.dimension;
        try self.showDownloadTerrain();
    }

    try self.mc.respawn(true, packet.dimension);
}

/// java: NetClientHandler.func_12245_a(LPacket60Explosion;)V
pub fn func_12245_a(self: *NetClientHandler, packet: *Packet60Explosion) !void {
    var explosion: Explosion = .init(self.mc.the_world.?, null, packet.explosion_x, packet.explosion_y, packet.explosion_z, packet.explosion_size);
    // Borrowed: the packet frees it.
    explosion.destroyed_block_positions = packet.destroyed_block_positions.?;
    try explosion.doExplosionB(self.gpa, true);
}

/// java: NetClientHandler.func_20087_a(LPacket100OpenWindow;)V
pub fn func_20087_a(self: *NetClientHandler, packet: *Packet100OpenWindow) !void {
    if (packet.inventory_type >= 0 and packet.inventory_type <= 3) try self.needPlayer();
    if (packet.inventory_type == 0) {
        const title = try self.gpa.dupe(u8, packet.window_title.?);
        const chest = try InventoryBasic.init(self.gpa, title, packet.slots_count);
        oop.virtual(EntityPlayer, "displayGUIChest", self.player(), .{IInventory.from(InventoryBasic, chest)});
        self.player().crafting_inventory.?.window_id = packet.window_id;
    } else if (packet.inventory_type == 2) {
        const furnace = try TileEntityFurnace.init(self.gpa);
        oop.virtual(EntityPlayer, "displayGUIFurnace", self.player(), .{furnace});
        self.player().crafting_inventory.?.window_id = packet.window_id;
    } else if (packet.inventory_type == 3) {
        const dispenser = try TileEntityDispenser.init(self.gpa);
        oop.virtual(EntityPlayer, "displayGUIDispenser", self.player(), .{dispenser});
        self.player().crafting_inventory.?.window_id = packet.window_id;
    } else if (packet.inventory_type == 1) {
        const at = asEntity(self.player());
        oop.virtual(EntityPlayer, "displayWorkbenchGUI", self.player(), .{ MathHelper.floorDouble(at.pos_x), MathHelper.floorDouble(at.pos_y), MathHelper.floorDouble(at.pos_z) });
        self.player().crafting_inventory.?.window_id = packet.window_id;
    }
}

/// java: NetClientHandler.func_20088_a(LPacket103SetSlot;)V
pub fn func_20088_a(self: *NetClientHandler, packet: *Packet103SetSlot) !void {
    if (packet.window_id == -1) {
        const stack = if (packet.my_item_stack) |value| try self.heapStack(value) else null;
        self.player().inventory.setItemStack(stack);
    } else if (packet.window_id == 0 and packet.item_slot >= 36 and packet.item_slot < 45) {
        const old = self.player().inventory_slots.?.getSlot(packet.item_slot).getStack();
        if (packet.my_item_stack) |*value| {
            if (old == null or old.?.stack_size < value.stack_size) value.animations_to_go = 5;
        }

        const stack = if (packet.my_item_stack) |value| try self.heapStack(value) else null;
        self.player().inventory_slots.?.putStackInSlot(packet.item_slot, stack);
    } else if (packet.window_id == self.player().crafting_inventory.?.window_id) {
        try needSlot(self.player().crafting_inventory.?, packet.item_slot);
        const stack = if (packet.my_item_stack) |value| try self.heapStack(value) else null;
        self.player().crafting_inventory.?.putStackInSlot(packet.item_slot, stack);
    }
}

/// java: NetClientHandler.func_20089_a(LPacket106Transaction;)V
pub fn func_20089_a(self: *NetClientHandler, packet: *Packet106Transaction) !void {
    var container: ?*Container = null;
    if (packet.window_id == 0) {
        container = self.player().inventory_slots;
    } else if (packet.window_id == self.player().crafting_inventory.?.window_id) {
        container = self.player().crafting_inventory;
    }

    if (container) |found| {
        if (packet.field_20030_c) {
            oop.virtual(Container, "func_20113_a", found, .{packet.field_20028_b});
        } else {
            oop.virtual(Container, "func_20110_b", found, .{packet.field_20028_b});
            const answer = try Packet106Transaction.initTransaction(self.gpa, packet.window_id, packet.field_20028_b, true);
            self.addToSendQueue(&answer.base);
        }
    }
}

/// java: NetClientHandler.func_20094_a(LPacket104WindowItems;)V
pub fn func_20094_a(self: *NetClientHandler, packet: *Packet104WindowItems) !void {
    var container: *Container = undefined;
    if (packet.window_id == 0) {
        container = self.player().inventory_slots.?;
    } else if (packet.window_id == self.player().crafting_inventory.?.window_id) {
        container = self.player().crafting_inventory.?;
    } else return;

    const items = packet.item_stack.?;
    if (items.len > container.slots.items.len) return error.IndexOutOfBounds;
    const stacks = try self.gpa.alloc(?*ItemStack, items.len);
    defer self.gpa.free(stacks);
    for (stacks, items) |*stack, item| {
        stack.* = if (item) |value| try self.heapStack(value) else null;
    }
    container.putStacksInSlots(stacks);
}

/// java: NetClientHandler.handleSignUpdate(LPacket130UpdateSign;)V
pub fn handleSignUpdate(self: *NetClientHandler, packet: *Packet130UpdateSign) !void {
    const world = self.mc.the_world.?;
    if (world.blockExists(packet.x_position, packet.y_position, packet.z_position)) {
        const tile = world.getBlockTileEntity(packet.x_position, packet.y_position, packet.z_position) orelse return;
        if (oop.instanceOf(TileEntitySign, tile)) {
            const sign = oop.cast(TileEntitySign, tile);

            // The packet's lines die with it; the sign's own are never freed.
            for (&sign.sign_text, packet.sign_lines.?) |*text, line| {
                text.* = try sign.gpa.dupe(u8, line.?);
            }

            sign.base.onInventoryChanged();
        }
    }
}

/// java: NetClientHandler.func_20090_a(LPacket105UpdateProgressbar;)V
pub fn func_20090_a(self: *NetClientHandler, packet: *Packet105UpdateProgressbar) !void {
    self.netHandler().registerPacket(&packet.base);
    if (self.player().crafting_inventory) |container| {
        if (container.window_id == packet.window_id) {
            oop.virtual(Container, "func_20112_a", container, .{ packet.progress_bar, packet.progress_bar_value });
        }
    }
}

/// java: NetClientHandler.handlePlayerInventory(LPacket5PlayerInventory;)V
pub fn handlePlayerInventory(self: *NetClientHandler, packet: *Packet5PlayerInventory) !void {
    if (self.getEntityByID(packet.entity_id)) |entity| {
        // Another player has a hand and four pieces of armour. The other entities take no notice of the packet.
        if (oop.instanceOf(EntityOtherPlayerMP, entity) and (packet.slot < 0 or packet.slot > 4)) return error.ArrayIndexOutOfBounds;
        oop.virtual(Entity, "outfitWithItem", entity, .{ packet.slot, packet.item_id, packet.item_damage });
    }
}

/// java: NetClientHandler.func_20092_a(LPacket101CloseWindow;)V
pub fn func_20092_a(self: *NetClientHandler, _: *Packet101CloseWindow) !void {
    oop.virtual(EntityPlayer, "closeScreen", self.player(), .{});
}

/// java: NetClientHandler.handleNotePlay(LPacket54PlayNoteBlock;)V
pub fn handleNotePlay(self: *NetClientHandler, packet: *Packet54PlayNoteBlock) !void {
    self.mc.the_world.?.playNoteAt(packet.x_location, packet.y_location, packet.z_location, packet.instrument_type, packet.pitch);
}

/// java: NetClientHandler.func_25118_a(LPacket70Bed;)V
pub fn func_25118_a(self: *NetClientHandler, packet: *Packet70Bed) !void {
    const reason = packet.field_25019_b;
    if (reason >= 0 and reason < Packet70Bed.field_25020_a.len) {
        if (Packet70Bed.field_25020_a[@intCast(reason)]) |message| {
            try self.needPlayer();
            oop.virtual(EntityPlayer, "addChatMessage", self.player(), .{message});
        }
    }

    if ((reason == 1 or reason == 2) and self.world_client == null) return error.NullPointer;
    if (reason == 1) {
        self.client().base.worldInfo().setRaining(true);
        self.client().base.func_27158_h(1.0);
    } else if (reason == 2) {
        self.client().base.worldInfo().setRaining(false);
        self.client().base.func_27158_h(0.0);
    }
}

/// java: NetClientHandler.func_28116_a(LPacket131MapData;)V
pub fn func_28116_a(self: *NetClientHandler, packet: *Packet131MapData) !void {
    if (packet.map_id == Items.id.mapItem) {
        try self.needPlayer();
        const map = oop.cast(ItemMap, Item.itemsList[@intCast(Items.id.mapItem)].?);
        try map.func_28013_a(packet.damage, self.mc.the_world.?).func_28171_a(@ptrCast(packet.data.?));
    } else {
        std.log.scoped(.stdout).info("Unknown itemid: {d}", .{packet.damage});
    }
}

/// java: NetClientHandler.func_28115_a(LPacket61DoorChange;)V
pub fn func_28115_a(self: *NetClientHandler, packet: *Packet61DoorChange) !void {
    self.mc.the_world.?.playAuxSFX(packet.field_28050_a, packet.field_28053_c, packet.field_28052_d, packet.field_28051_e, packet.field_28049_b);
}

/// java: NetClientHandler.func_27245_a(LPacket200Statistic;)V
pub fn func_27245_a(self: *NetClientHandler, packet: *Packet200Statistic) !void {
    const own = oop.cast(EntityClientPlayerMP, self.player());
    own.func_27027_b(StatList.func_27361_a(packet.field_27052_a), packet.field_27051_b);
}

/// java: NetClientHandler.isServerHandler()Z
pub fn isServerHandler(_: *NetClientHandler) bool {
    return false;
}
