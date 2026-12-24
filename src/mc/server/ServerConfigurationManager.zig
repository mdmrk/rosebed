const std = @import("std");

const java = @import("java");

const TileEntity = @import("../block/TileEntity.zig");
const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const Packet = @import("../net/Packet.zig");
const Packet3Chat = @import("../net/Packet3Chat.zig");
const Packet4UpdateTime = @import("../net/Packet4UpdateTime.zig");
const Packet9Respawn = @import("../net/Packet9Respawn.zig");
const Packet70Bed = @import("../net/Packet70Bed.zig");
const PropertyManager = @import("../util/PropertyManager.zig");
const ChunkProviderServer = @import("../world/ChunkProviderServer.zig");
const IPlayerFileData = @import("../world/IPlayerFileData.zig");
const ItemInWorldManager = @import("../world/ItemInWorldManager.zig");
const PlayerManager = @import("../world/PlayerManager.zig");
const Teleporter = @import("../world/Teleporter.zig");
const ConsoleCommandHandler = @import("ConsoleCommandHandler.zig");

const Class = @This();

const oop = java.oop;
const EntityPlayerMP = ItemInWorldManager.EntityPlayerMP;
const WorldServer = ChunkProviderServer.WorldServer;
const StringSet = java.HashSet([]const u8, java.StringContext);

// TODO(port: entitytracker)
pub const EntityTracker = struct {
    ptr: *anyopaque,
    removeTrackedPlayerSymmetricFn: *const fn (*anyopaque, *EntityPlayerMP) anyerror!void,
    untrackEntityFn: *const fn (*anyopaque, *Entity) anyerror!void,
};

// TODO(port: server-2)
pub const NetLoginHandler = struct {
    ptr: *anyopaque,
    /// What netManager.getRemoteAddress().toString() gives.
    remote_address: []const u8,
    kickUserFn: *const fn (*anyopaque, []const u8) anyerror!void,
};

// TODO(port: MinecraftServer)
pub const MinecraftServer = struct {
    config_manager: ?*Class = null,
    world_mngr: []const *WorldServer = &.{},
    property_manager_obj: *PropertyManager,
    entity_tracker: [2]EntityTracker = undefined,
    /// Where getFile resolves names.
    directory: []const u8 = ".",
    ptr: *anyopaque,
    initiateShutdownFn: *const fn (*anyopaque) void,
    // TODO(port: EntityPlayerMP) the constructor.
    newPlayerFn: ?*const fn (*anyopaque, *WorldServer, []const u8, ItemInWorldManager) anyerror!*EntityPlayerMP = null,

    pub fn getFile(self: *const MinecraftServer, gpa: std.mem.Allocator, name: []const u8) ![]u8 {
        return std.fs.path.join(gpa, &.{ self.directory, name });
    }

    pub fn getWorldManager(self: *const MinecraftServer, dimension: i32) *WorldServer {
        return if (dimension == -1) self.world_mngr[1] else self.world_mngr[0];
    }

    pub fn getEntityTracker(self: *const MinecraftServer, dimension: i32) EntityTracker {
        return if (dimension == -1) self.entity_tracker[1] else self.entity_tracker[0];
    }
};

/// Stands in for a subclass: what a test overrides.
pub const Hooks = struct {
    ptr: *anyopaque,
    vtable: *const VTable,

    pub const VTable = struct {
        getPlayerList: *const fn (*anyopaque, std.mem.Allocator) anyerror![]const u8,
        savePlayerStates: *const fn (*anyopaque) anyerror!void,
        opPlayer: *const fn (*anyopaque, []const u8) anyerror!void,
        deopPlayer: *const fn (*anyopaque, []const u8) anyerror!void,
        sendChatMessageToPlayer: *const fn (*anyopaque, []const u8, []const u8) anyerror!void,
        banIP: *const fn (*anyopaque, []const u8) anyerror!void,
        pardonIP: *const fn (*anyopaque, []const u8) anyerror!void,
        banPlayer: *const fn (*anyopaque, []const u8) anyerror!void,
        pardonPlayer: *const fn (*anyopaque, []const u8) anyerror!void,
        getPlayerEntity: *const fn (*anyopaque, []const u8) ?*EntityPlayerMP,
        sendPacketToAllPlayers: *const fn (*anyopaque, *Packet) anyerror!void,
        sendPacketToPlayer: *const fn (*anyopaque, []const u8, *Packet) anyerror!bool,
        sendChatMessageToAllOps: *const fn (*anyopaque, []const u8) anyerror!void,
        addToWhiteList: *const fn (*anyopaque, []const u8) anyerror!void,
        removeFromWhiteList: *const fn (*anyopaque, []const u8) anyerror!void,
        getWhiteListedIPs: *const fn (*anyopaque) []const []const u8,
        reloadWhiteList: *const fn (*anyopaque) anyerror!void,
    };
};

fn logWarning(message: []const u8) void {
    std.log.warn("{s}", .{message});
}

/// java: ServerConfigurationManager.<clinit>()V
pub var logger: *const fn ([]const u8) void = logWarning;

// Owns the player managers and the strings of the four sets.
gpa: std.mem.Allocator,
player_entities: std.ArrayList(*EntityPlayerMP) = .empty,
mc_server: *MinecraftServer,
player_manager_obj: [2]?*PlayerManager = .{ null, null },
max_players: i32 = 0,
banned_players: StringSet = .empty,
banned_ips: StringSet = .empty,
ops: StringSet = .empty,
white_listed_ips: StringSet = .empty,
banned_players_file: []u8 = &.{},
ip_ban_file: []u8 = &.{},
op_file: []u8 = &.{},
whitelist_players_file: []u8 = &.{},
player_nbt_manager_obj: ?IPlayerFileData = null,
white_list_enforced: bool = false,
hooks: ?Hooks = null,

fn worldManagerOf(ptr: *anyopaque, dimension: i32) *WorldServer {
    const server: *MinecraftServer = @ptrCast(@alignCast(ptr));
    return server.getWorldManager(dimension);
}

/// java: ServerConfigurationManager.<init>(LMinecraftServer;)V
pub fn init(gpa: std.mem.Allocator, mc_server: *MinecraftServer) !*Class {
    const self = try gpa.create(Class);
    self.* = .{ .gpa = gpa, .mc_server = mc_server };
    errdefer self.deinit();
    self.banned_players_file = try mc_server.getFile(gpa, "banned-players.txt");
    self.ip_ban_file = try mc_server.getFile(gpa, "banned-ips.txt");
    self.op_file = try mc_server.getFile(gpa, "ops.txt");
    self.whitelist_players_file = try mc_server.getFile(gpa, "white-list.txt");
    const var2 = try mc_server.property_manager_obj.getIntProperty("view-distance", 10);
    const server: PlayerManager.MinecraftServer = .{ .ptr = mc_server, .getWorldManagerFn = worldManagerOf };
    self.player_manager_obj[0] = try PlayerManager.init(gpa, server, 0, var2);
    self.player_manager_obj[1] = try PlayerManager.init(gpa, server, -1, var2);
    self.max_players = try mc_server.property_manager_obj.getIntProperty("max-players", 20);
    self.white_list_enforced = try mc_server.property_manager_obj.getBooleanProperty("white-list", false);
    try self.readBannedPlayers();
    try self.loadBannedList();
    try self.loadOps();
    try self.loadWhiteList();
    self.writeBannedPlayers();
    self.saveBannedList();
    self.saveOps();
    self.saveWhiteList();
    return self;
}

pub fn deinit(self: *Class) void {
    for (self.player_manager_obj) |manager| if (manager) |m| m.deinit();
    for ([_]*StringSet{ &self.banned_players, &self.banned_ips, &self.ops, &self.white_listed_ips }) |set| {
        self.freeKeys(set);
        set.deinit(self.gpa);
    }
    self.gpa.free(self.banned_players_file);
    self.gpa.free(self.ip_ban_file);
    self.gpa.free(self.op_file);
    self.gpa.free(self.whitelist_players_file);
    self.player_entities.deinit(self.gpa);
    self.gpa.destroy(self);
}

/// java: ServerConfigurationManager.setPlayerManager([LWorldServer;)V
pub fn setPlayerManager(self: *Class, worlds: []const *WorldServer) void {
    self.player_nbt_manager_obj = worlds[0].base.getWorldFile().?.getPlayerFileData();
}

/// java: ServerConfigurationManager.func_28172_a(LEntityPlayerMP;)V
pub fn func_28172_a(self: *Class, player: *EntityPlayerMP) !void {
    try self.player_manager_obj[0].?.removePlayer(player);
    try self.player_manager_obj[1].?.removePlayer(player);
    try self.getPlayerManager(player.base.dimension).addPlayer(player);
    const var2 = self.mc_server.getWorldManager(player.base.dimension);
    try loadChunkAt(var2, player);
}

/// java: ServerConfigurationManager.getMaxTrackingDistance()I
pub fn getMaxTrackingDistance(self: *Class) i32 {
    return self.player_manager_obj[0].?.getMaxTrackingDistance();
}

/// java: ServerConfigurationManager.getPlayerManager(I)LPlayerManager;
fn getPlayerManager(self: *Class, dimension: i32) *PlayerManager {
    return if (dimension == -1) self.player_manager_obj[1].? else self.player_manager_obj[0].?;
}

/// java: ServerConfigurationManager.readPlayerDataFromFile(LEntityPlayerMP;)V
pub fn readPlayerDataFromFile(self: *Class, player: *EntityPlayerMP) !void {
    try self.player_nbt_manager_obj.?.readPlayerData(&player.base);
}

/// java: ServerConfigurationManager.playerLoggedIn(LEntityPlayerMP;)V
pub fn playerLoggedIn(self: *Class, player: *EntityPlayerMP) !void {
    try self.player_entities.append(self.gpa, player);
    const var2 = self.mc_server.getWorldManager(player.base.dimension);
    try loadChunkAt(var2, player);
    moveOutOfBlocks(var2, player);
    _ = var2.base.entityJoinedWorld(entityOf(player));
    try self.getPlayerManager(player.base.dimension).addPlayer(player);
}

/// java: ServerConfigurationManager.func_613_b(LEntityPlayerMP;)V
pub fn func_613_b(self: *Class, player: *EntityPlayerMP) !void {
    try self.getPlayerManager(player.base.dimension).func_543_c(player);
}

/// java: ServerConfigurationManager.playerLoggedOut(LEntityPlayerMP;)V
pub fn playerLoggedOut(self: *Class, player: *EntityPlayerMP) !void {
    try self.player_nbt_manager_obj.?.writePlayerData(&player.base);
    // The server's name for it is removePlayerForLogoff.
    self.mc_server.getWorldManager(player.base.dimension).base.setEntityDead(entityOf(player));
    self.removeFromList(player);
    try self.getPlayerManager(player.base.dimension).removePlayer(player);
}

/// java: ServerConfigurationManager.login(LNetLoginHandler;Ljava/lang/String;)LEntityPlayerMP;
pub fn login(self: *Class, handler: NetLoginHandler, username: []const u8) !?*EntityPlayerMP {
    var arena_state: std.heap.ArenaAllocator = .init(self.gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    if (self.banned_players.contains(try normalize(arena, username))) {
        try handler.kickUserFn(handler.ptr, "You are banned from this server!");
        return null;
    } else if (!try self.isAllowedToLogin(username)) {
        try handler.kickUserFn(handler.ptr, "You are not white-listed on this server!");
        return null;
    } else {
        var var3 = handler.remote_address;
        var3 = var3[if (std.mem.indexOfScalar(u8, var3, '/')) |slash| slash + 1 else 0..];
        var3 = var3[0 .. std.mem.indexOfScalar(u8, var3, ':') orelse return error.StringIndexOutOfBounds];
        if (self.banned_ips.contains(var3)) {
            try handler.kickUserFn(handler.ptr, "Your IP address is banned from this server!");
            return null;
        } else if (self.playerCount() >= self.max_players) {
            try handler.kickUserFn(handler.ptr, "The server is full!");
            return null;
        } else {
            // Kicking removes the player from the list while it is walked.
            var var4: usize = 0;
            while (var4 < self.player_entities.items.len) : (var4 += 1) {
                const var5 = self.player_entities.items[var4];
                if (ConsoleCommandHandler.equalsIgnoreCase(var5.base.username, username)) {
                    try var5.player_net_server_handler.kickPlayer("You logged in from another location");
                }
            }

            const world = self.mc_server.getWorldManager(0);
            return try self.mc_server.newPlayerFn.?(self.mc_server.ptr, world, username, .init(self.mc_server.getWorldManager(0).base));
        }
    }
}

/// java: ServerConfigurationManager.recreatePlayerEntity(LEntityPlayerMP;I)LEntityPlayerMP;
pub fn recreatePlayerEntity(self: *Class, var1: *EntityPlayerMP, dimension: i32) !*EntityPlayerMP {
    const tracker = self.mc_server.getEntityTracker(var1.base.dimension);
    try tracker.removeTrackedPlayerSymmetricFn(tracker.ptr, var1);
    const untracker = self.mc_server.getEntityTracker(var1.base.dimension);
    try untracker.untrackEntityFn(untracker.ptr, entityOf(var1));
    try self.getPlayerManager(var1.base.dimension).removePlayer(var1);
    self.removeFromList(var1);
    self.mc_server.getWorldManager(var1.base.dimension).base.removePlayer(entityOf(var1));
    const var3 = var1.base.getPlayerSpawnCoordinate();
    var1.base.dimension = dimension;
    const var4 = try self.mc_server.newPlayerFn.?(
        self.mc_server.ptr,
        self.mc_server.getWorldManager(var1.base.dimension),
        var1.base.username,
        .init(self.mc_server.getWorldManager(var1.base.dimension).base),
    );
    entityOf(var4).entity_id = entityOf(var1).entity_id;
    var4.player_net_server_handler = var1.player_net_server_handler;
    const var5 = self.mc_server.getWorldManager(var1.base.dimension);
    if (var3) |spawn| {
        if (try EntityPlayer.func_25060_a(self.mc_server.getWorldManager(var1.base.dimension).base, spawn)) |var6| {
            oop.virtual(Entity, "setLocationAndAngles", entityOf(var4), .{
                @as(f64, @as(f32, @floatFromInt(var6.x)) + 0.5),
                @as(f64, @as(f32, @floatFromInt(var6.y)) + 0.1),
                @as(f64, @as(f32, @floatFromInt(var6.z)) + 0.5),
                @as(f32, 0.0),
                @as(f32, 0.0),
            });
            var4.base.setPlayerSpawnCoordinate(spawn);
        } else {
            try send(var4, try Packet70Bed.initReason(self.gpa, 0));
        }
    }

    try loadChunkAt(var5, var4);
    moveOutOfBlocks(var5, var4);

    try send(var4, try Packet9Respawn.initDimension(self.gpa, java.int.i2b(var4.base.dimension)));
    try teleport(var4);
    try self.func_28170_a(var4, var5);
    try self.getPlayerManager(var4.base.dimension).addPlayer(var4);
    _ = var5.base.entityJoinedWorld(entityOf(var4));
    try self.player_entities.append(self.gpa, var4);
    try var4.func_20057_k();
    try var4.func_22068_s();
    return var4;
}

/// java: ServerConfigurationManager.sendPlayerToOtherDimension(LEntityPlayerMP;)V
pub fn sendPlayerToOtherDimension(self: *Class, var1: *EntityPlayerMP) !void {
    const var2 = self.mc_server.getWorldManager(var1.base.dimension);
    const var11: i8 = if (var1.base.dimension == -1) 0 else -1;

    var1.base.dimension = var11;
    const var4 = self.mc_server.getWorldManager(var1.base.dimension);
    try send(var1, try Packet9Respawn.initDimension(self.gpa, java.int.i2b(var1.base.dimension)));
    const entity = entityOf(var1);
    var2.base.removePlayer(entity);
    entity.is_dead = false;
    var var5 = entity.pos_x;
    var var7 = entity.pos_z;
    const var9: f64 = 8.0;
    if (var1.base.dimension == -1) {
        var5 /= var9;
        var7 /= var9;
    } else {
        var5 *= var9;
        var7 *= var9;
    }
    oop.virtual(Entity, "setLocationAndAngles", entity, .{ var5, entity.pos_y, var7, entity.rotation_yaw, entity.rotation_pitch });
    if (oop.virtual(Entity, "isEntityAlive", entity, .{})) {
        var2.base.updateEntityWithOptionalForce(entity, false);
    }

    if (oop.virtual(Entity, "isEntityAlive", entity, .{})) {
        _ = var4.base.entityJoinedWorld(entity);
        oop.virtual(Entity, "setLocationAndAngles", entity, .{ var5, entity.pos_y, var7, entity.rotation_yaw, entity.rotation_pitch });
        var4.base.updateEntityWithOptionalForce(entity, false);
        var4.chunk_provider_server.?.chunk_load_override = true;
        var teleporter: Teleporter = .init();
        teleporter.func_4107_a(var4.base, entity);
        var4.chunk_provider_server.?.chunk_load_override = false;
    }

    try self.func_28172_a(var1);
    try teleport(var1);
    var1.setWorldHandler(var4.base);
    try self.func_28170_a(var1, var4);
    try self.func_30008_g(var1);
}

/// java: ServerConfigurationManager.onTick()V
pub fn onTick(self: *Class) !void {
    for (self.player_manager_obj) |manager| {
        try manager.?.updatePlayerInstances();
    }
}

/// java: ServerConfigurationManager.markBlockNeedsUpdate(IIII)V
pub fn markBlockNeedsUpdate(self: *Class, x: i32, y: i32, z: i32, dimension: i32) !void {
    try self.getPlayerManager(dimension).markBlockNeedsUpdate(x, y, z);
}

/// java: ServerConfigurationManager.sendPacketToAllPlayers(LPacket;)V
pub fn sendPacketToAllPlayers(self: *Class, packet: *Packet) !void {
    if (self.hooks) |h| return h.vtable.sendPacketToAllPlayers(h.ptr, packet);
    var var2: usize = 0;
    while (var2 < self.player_entities.items.len) : (var2 += 1) {
        try self.player_entities.items[var2].player_net_server_handler.sendPacket(packet);
    }
}

/// java: ServerConfigurationManager.sendPacketToAllPlayersInDimension(LPacket;I)V
pub fn sendPacketToAllPlayersInDimension(self: *Class, packet: *Packet, dimension: i32) !void {
    var var3: usize = 0;
    while (var3 < self.player_entities.items.len) : (var3 += 1) {
        const var4 = self.player_entities.items[var3];
        if (var4.base.dimension == dimension) {
            try var4.player_net_server_handler.sendPacket(packet);
        }
    }
}

/// java: ServerConfigurationManager.getPlayerList()Ljava/lang/String;
pub fn getPlayerList(self: *Class, gpa: std.mem.Allocator) ![]const u8 {
    if (self.hooks) |h| return h.vtable.getPlayerList(h.ptr, gpa);
    var var1: std.ArrayList(u8) = .empty;
    errdefer var1.deinit(gpa);
    for (self.player_entities.items, 0..) |player, var2| {
        if (var2 > 0) try var1.appendSlice(gpa, ", ");
        try var1.appendSlice(gpa, player.base.username);
    }
    return var1.toOwnedSlice(gpa);
}

/// java: ServerConfigurationManager.banPlayer(Ljava/lang/String;)V
pub fn banPlayer(self: *Class, name: []const u8) !void {
    if (self.hooks) |h| return h.vtable.banPlayer(h.ptr, name);
    try self.addLowered(&self.banned_players, name);
    self.writeBannedPlayers();
}

/// java: ServerConfigurationManager.pardonPlayer(Ljava/lang/String;)V
pub fn pardonPlayer(self: *Class, name: []const u8) !void {
    if (self.hooks) |h| return h.vtable.pardonPlayer(h.ptr, name);
    try self.removeLowered(&self.banned_players, name);
    self.writeBannedPlayers();
}

/// java: ServerConfigurationManager.readBannedPlayers()V
fn readBannedPlayers(self: *Class) !void {
    try self.loadSet(&self.banned_players, self.banned_players_file, "Failed to load ban list: ");
}

/// java: ServerConfigurationManager.writeBannedPlayers()V
fn writeBannedPlayers(self: *Class) void {
    self.saveSet(&self.banned_players, self.banned_players_file, "Failed to save ban list: ");
}

/// java: ServerConfigurationManager.banIP(Ljava/lang/String;)V
pub fn banIP(self: *Class, ip: []const u8) !void {
    if (self.hooks) |h| return h.vtable.banIP(h.ptr, ip);
    try self.addLowered(&self.banned_ips, ip);
    self.saveBannedList();
}

/// java: ServerConfigurationManager.pardonIP(Ljava/lang/String;)V
pub fn pardonIP(self: *Class, ip: []const u8) !void {
    if (self.hooks) |h| return h.vtable.pardonIP(h.ptr, ip);
    try self.removeLowered(&self.banned_ips, ip);
    self.saveBannedList();
}

/// java: ServerConfigurationManager.loadBannedList()V
fn loadBannedList(self: *Class) !void {
    try self.loadSet(&self.banned_ips, self.ip_ban_file, "Failed to load ip ban list: ");
}

/// java: ServerConfigurationManager.saveBannedList()V
fn saveBannedList(self: *Class) void {
    self.saveSet(&self.banned_ips, self.ip_ban_file, "Failed to save ip ban list: ");
}

/// java: ServerConfigurationManager.opPlayer(Ljava/lang/String;)V
pub fn opPlayer(self: *Class, name: []const u8) !void {
    if (self.hooks) |h| return h.vtable.opPlayer(h.ptr, name);
    try self.addLowered(&self.ops, name);
    self.saveOps();
}

/// java: ServerConfigurationManager.deopPlayer(Ljava/lang/String;)V
pub fn deopPlayer(self: *Class, name: []const u8) !void {
    if (self.hooks) |h| return h.vtable.deopPlayer(h.ptr, name);
    try self.removeLowered(&self.ops, name);
    self.saveOps();
}

/// java: ServerConfigurationManager.loadOps()V
fn loadOps(self: *Class) !void {
    try self.loadSet(&self.ops, self.op_file, "Failed to load ip ban list: ");
}

/// java: ServerConfigurationManager.saveOps()V
fn saveOps(self: *Class) void {
    self.saveSet(&self.ops, self.op_file, "Failed to save ip ban list: ");
}

/// java: ServerConfigurationManager.loadWhiteList()V
fn loadWhiteList(self: *Class) !void {
    try self.loadSet(&self.white_listed_ips, self.whitelist_players_file, "Failed to load white-list: ");
}

/// java: ServerConfigurationManager.saveWhiteList()V
fn saveWhiteList(self: *Class) void {
    self.saveSet(&self.white_listed_ips, self.whitelist_players_file, "Failed to save white-list: ");
}

/// java: ServerConfigurationManager.isAllowedToLogin(Ljava/lang/String;)Z
pub fn isAllowedToLogin(self: *Class, name: []const u8) !bool {
    var arena_state: std.heap.ArenaAllocator = .init(self.gpa);
    defer arena_state.deinit();
    const var1 = try normalize(arena_state.allocator(), name);
    return !self.white_list_enforced or self.ops.contains(var1) or self.white_listed_ips.contains(var1);
}

/// java: ServerConfigurationManager.isOp(Ljava/lang/String;)Z
pub fn isOp(self: *Class, name: []const u8) !bool {
    var arena_state: std.heap.ArenaAllocator = .init(self.gpa);
    defer arena_state.deinit();
    return self.ops.contains(try normalize(arena_state.allocator(), name));
}

/// java: ServerConfigurationManager.getPlayerEntity(Ljava/lang/String;)LEntityPlayerMP;
pub fn getPlayerEntity(self: *Class, name: []const u8) ?*EntityPlayerMP {
    if (self.hooks) |h| return h.vtable.getPlayerEntity(h.ptr, name);
    for (self.player_entities.items) |var3| {
        if (ConsoleCommandHandler.equalsIgnoreCase(var3.base.username, name)) return var3;
    }
    return null;
}

/// java: ServerConfigurationManager.sendChatMessageToPlayer(Ljava/lang/String;Ljava/lang/String;)V
pub fn sendChatMessageToPlayer(self: *Class, name: []const u8, message: []const u8) !void {
    if (self.hooks) |h| return h.vtable.sendChatMessageToPlayer(h.ptr, name, message);
    if (self.getPlayerEntity(name)) |var3| {
        try send(var3, try Packet3Chat.initMessage(self.gpa, message));
    }
}

/// java: ServerConfigurationManager.sendPacketToPlayersAroundPoint(DDDDILPacket;)V
pub fn sendPacketToPlayersAroundPoint(self: *Class, x: f64, y: f64, z: f64, radius: f64, dimension: i32, packet: *Packet) !void {
    try self.func_28171_a(null, x, y, z, radius, dimension, packet);
}

/// java: ServerConfigurationManager.func_28171_a(LEntityPlayer;DDDDILPacket;)V
pub fn func_28171_a(self: *Class, except: ?*EntityPlayer, x: f64, y: f64, z: f64, radius: f64, dimension: i32, packet: *Packet) !void {
    var var12: usize = 0;
    while (var12 < self.player_entities.items.len) : (var12 += 1) {
        const var13 = self.player_entities.items[var12];
        if (@as(?*EntityPlayer, &var13.base) != except and var13.base.dimension == dimension) {
            const entity = entityOf(var13);
            const var14 = x - entity.pos_x;
            const var16 = y - entity.pos_y;
            const var18 = z - entity.pos_z;
            if (var14 * var14 + var16 * var16 + var18 * var18 < radius * radius) {
                try var13.player_net_server_handler.sendPacket(packet);
            }
        }
    }
}

/// java: ServerConfigurationManager.sendChatMessageToAllOps(Ljava/lang/String;)V
pub fn sendChatMessageToAllOps(self: *Class, message: []const u8) !void {
    if (self.hooks) |h| return h.vtable.sendChatMessageToAllOps(h.ptr, message);
    const var2 = try Packet3Chat.initMessage(self.gpa, message);
    defer var2.base.release();

    var var3: usize = 0;
    while (var3 < self.player_entities.items.len) : (var3 += 1) {
        const var4 = self.player_entities.items[var3];
        if (try self.isOp(var4.base.username)) {
            try var4.player_net_server_handler.sendPacket(&var2.base);
        }
    }
}

/// java: ServerConfigurationManager.sendPacketToPlayer(Ljava/lang/String;LPacket;)Z
pub fn sendPacketToPlayer(self: *Class, name: []const u8, packet: *Packet) !bool {
    if (self.hooks) |h| return h.vtable.sendPacketToPlayer(h.ptr, name, packet);
    if (self.getPlayerEntity(name)) |var3| {
        try var3.player_net_server_handler.sendPacket(packet);
        return true;
    } else {
        return false;
    }
}

/// java: ServerConfigurationManager.savePlayerStates()V
pub fn savePlayerStates(self: *Class) !void {
    if (self.hooks) |h| return h.vtable.savePlayerStates(h.ptr);
    var var1: usize = 0;
    while (var1 < self.player_entities.items.len) : (var1 += 1) {
        try self.player_nbt_manager_obj.?.writePlayerData(&self.player_entities.items[var1].base);
    }
}

/// java: ServerConfigurationManager.sentTileEntityToPlayer(IIILTileEntity;)V
pub fn sentTileEntityToPlayer(_: *Class, _: i32, _: i32, _: i32, _: *TileEntity) void {}

/// java: ServerConfigurationManager.addToWhiteList(Ljava/lang/String;)V
pub fn addToWhiteList(self: *Class, name: []const u8) !void {
    if (self.hooks) |h| return h.vtable.addToWhiteList(h.ptr, name);
    try self.addKey(&self.white_listed_ips, name);
    self.saveWhiteList();
}

/// java: ServerConfigurationManager.removeFromWhiteList(Ljava/lang/String;)V
pub fn removeFromWhiteList(self: *Class, name: []const u8) !void {
    if (self.hooks) |h| return h.vtable.removeFromWhiteList(h.ptr, name);
    self.removeKey(&self.white_listed_ips, name);
    self.saveWhiteList();
}

/// java: ServerConfigurationManager.getWhiteListedIPs()Ljava/util/Set;
/// The names in the iteration order of the set; the caller frees the slice, not the names.
pub fn getWhiteListedIPs(self: *Class, gpa: std.mem.Allocator) ![]const []const u8 {
    if (self.hooks) |h| return gpa.dupe([]const u8, h.vtable.getWhiteListedIPs(h.ptr));
    var names: std.ArrayList([]const u8) = .empty;
    errdefer names.deinit(gpa);
    var it = self.white_listed_ips.iterator();
    while (it.next()) |node| try names.append(gpa, node.key);
    return names.toOwnedSlice(gpa);
}

/// java: ServerConfigurationManager.reloadWhiteList()V
pub fn reloadWhiteList(self: *Class) !void {
    if (self.hooks) |h| return h.vtable.reloadWhiteList(h.ptr);
    try self.loadWhiteList();
}

/// java: ServerConfigurationManager.func_28170_a(LEntityPlayerMP;LWorldServer;)V
pub fn func_28170_a(self: *Class, player: *EntityPlayerMP, world: *WorldServer) !void {
    try send(player, try Packet4UpdateTime.initTime(self.gpa, world.base.getWorldTime()));
    // The server's name for it is func_27068_v.
    if (world.base.isRaining()) {
        try send(player, try Packet70Bed.initReason(self.gpa, 1));
    }
}

/// java: ServerConfigurationManager.func_30008_g(LEntityPlayerMP;)V
pub fn func_30008_g(_: *Class, player: *EntityPlayerMP) !void {
    try player.func_28017_a(player.base.inventory_slots.?);
    try player.func_30001_B();
}

fn entityOf(player: *EntityPlayerMP) *Entity {
    return oop.cast(Entity, &player.base);
}

// Takes over the reference of a new packet.
fn send(player: *EntityPlayerMP, packet: anytype) !void {
    defer packet.base.release();
    try player.player_net_server_handler.sendPacket(&packet.base);
}

fn teleport(player: *EntityPlayerMP) !void {
    const entity = entityOf(player);
    try player.player_net_server_handler.teleportTo(entity.pos_x, entity.pos_y, entity.pos_z, entity.rotation_yaw, entity.rotation_pitch);
}

fn loadChunkAt(world: *WorldServer, player: *EntityPlayerMP) !void {
    const entity = entityOf(player);
    _ = try world.chunk_provider_server.?.loadChunk(world.base.gpa, java.int.d2i(entity.pos_x) >> 4, java.int.d2i(entity.pos_z) >> 4);
}

fn moveOutOfBlocks(world: *WorldServer, player: *EntityPlayerMP) void {
    const entity = entityOf(player);
    while (world.base.getCollidingBoundingBoxes(entity, &entity.bounding_box).len != 0) {
        oop.virtual(Entity, "setPosition", entity, .{ entity.pos_x, entity.pos_y + 1.0, entity.pos_z });
    }
}

// List.size() as an int.
fn playerCount(self: *const Class) i32 {
    return @intCast(self.player_entities.items.len);
}

// List.remove(Object): the first one that equals it, which for entities compares ids.
fn removeFromList(self: *Class, player: *EntityPlayerMP) void {
    for (self.player_entities.items, 0..) |other, i| {
        if (entityOf(player).equals(entityOf(other))) {
            _ = self.player_entities.orderedRemove(i);
            return;
        }
    }
}

// s.trim().toLowerCase()
fn normalize(arena: std.mem.Allocator, s: []const u8) ![]const u8 {
    return ConsoleCommandHandler.toLowerCase(arena, ConsoleCommandHandler.trim(s));
}

fn addKey(self: *Class, set: *StringSet, key: []const u8) !void {
    if (set.contains(key)) return;
    const owned = try self.gpa.dupe(u8, key);
    errdefer self.gpa.free(owned);
    _ = try set.add(self.gpa, owned);
}

fn removeKey(self: *Class, set: *StringSet, key: []const u8) void {
    var it = set.iterator();
    while (it.next()) |node| {
        if (std.mem.eql(u8, node.key, key)) {
            const owned = node.key;
            _ = set.remove(self.gpa, owned);
            self.gpa.free(owned);
            return;
        }
    }
}

fn addLowered(self: *Class, set: *StringSet, name: []const u8) !void {
    var arena_state: std.heap.ArenaAllocator = .init(self.gpa);
    defer arena_state.deinit();
    try self.addKey(set, try ConsoleCommandHandler.toLowerCase(arena_state.allocator(), name));
}

fn removeLowered(self: *Class, set: *StringSet, name: []const u8) !void {
    var arena_state: std.heap.ArenaAllocator = .init(self.gpa);
    defer arena_state.deinit();
    self.removeKey(set, try ConsoleCommandHandler.toLowerCase(arena_state.allocator(), name));
}

fn freeKeys(self: *Class, set: *StringSet) void {
    var it = set.iterator();
    while (it.next()) |node| self.gpa.free(node.key);
    set.clear(self.gpa);
}

fn warn(self: *Class, prefix: []const u8, e: anyerror) void {
    const message = std.fmt.allocPrint(self.gpa, "{s}{t}", .{ prefix, e }) catch return logger(prefix);
    defer self.gpa.free(message);
    logger(message);
}

// The body the four loaders share.
fn loadSet(self: *Class, set: *StringSet, path: []const u8, failure: []const u8) !void {
    self.freeKeys(set);
    const text = std.Io.Dir.cwd().readFileAlloc(self.mc_server.property_manager_obj.io, path, self.gpa, .unlimited) catch |e| switch (e) {
        error.OutOfMemory => return error.OutOfMemory,
        else => return self.warn(failure, e),
    };
    defer self.gpa.free(text);
    var arena_state: std.heap.ArenaAllocator = .init(self.gpa);
    defer arena_state.deinit();
    // BufferedReader.readLine: \n, \r or \r\n ends a line, and the end of the file ends the last one.
    var i: usize = 0;
    while (i < text.len) {
        const end = std.mem.indexOfAnyPos(u8, text, i, "\r\n") orelse text.len;
        try self.addKey(set, try normalize(arena_state.allocator(), text[i..end]));
        i = end + 1;
        if (end < text.len and text[end] == '\r' and i < text.len and text[i] == '\n') i += 1;
    }
}

// The body the four savers share. PrintWriter swallows what fails after the file is open.
fn saveSet(self: *Class, set: *StringSet, path: []const u8, failure: []const u8) void {
    const io = self.mc_server.property_manager_obj.io;
    const file = std.Io.Dir.cwd().createFile(io, path, .{}) catch |e| return self.warn(failure, e);
    defer file.close(io);
    var buffer: [512]u8 = undefined;
    var writer = file.writer(io, &buffer);
    var it = set.iterator();
    while (it.next()) |node| writer.interface.print("{s}\n", .{node.key}) catch return;
    writer.interface.flush() catch {};
}
