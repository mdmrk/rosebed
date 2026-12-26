const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Entity = @import("../entity/Entity.zig");
const MinecraftServer = @import("../server/MinecraftServer.zig");
const NetHandler = @import("NetHandler.zig");
const NetworkManager = @import("NetworkManager.zig");
const Packet = @import("Packet.zig");
const Packet1Login = @import("Packet1Login.zig");
const Packet255KickDisconnect = @import("Packet255KickDisconnect.zig");
const Packet2Handshake = @import("Packet2Handshake.zig");
const Packet3Chat = @import("Packet3Chat.zig");
const Packet4UpdateTime = @import("Packet4UpdateTime.zig");
const Packet6SpawnPosition = @import("Packet6SpawnPosition.zig");

const NetLoginHandler = @This();

fn logInfo(message: []const u8) void {
    std.log.info("{s}", .{message});
}

/// java: NetLoginHandler.<clinit>()V
pub var logger: *const fn ([]const u8) void = logInfo;
// Seeded on first use.
pub var rand: ?java.Random = null;

/// What ThreadLoginVerifier does; without one, online logins are refused (see DIVERGENCES.md).
pub var verify_login: ?*const fn (*NetLoginHandler, *Packet1Login) void = null;

gpa: std.mem.Allocator,
net_manager: *NetworkManager = undefined,
finished_processing: bool = false,
mc_server: *MinecraftServer,
login_timer: i32 = 0,
username: ?[]u8 = null,
// Written by the verifier's thread.
packet1login: std.atomic.Value(?*Packet1Login) = .init(null),
server_id_buffer: [16]u8 = undefined,
server_id_length: usize = 0,
// Java's exception from doLogin leaves processReadPackets and reaches the caller of tryLogin.
login_error: ?anyerror = null,
// The connection now belongs to a NetServerHandler.
handed_over: bool = false,

/// java: NetLoginHandler.<init>(LMinecraftServer;Ljava/net/Socket;Ljava/lang/String;)V
/// The name only labels Java's threads.
pub fn init(gpa: std.mem.Allocator, io: std.Io, mc_server: *MinecraftServer, socket: std.Io.net.Stream, _: []const u8) !*NetLoginHandler {
    const self = try gpa.create(NetLoginHandler);
    errdefer gpa.destroy(self);
    self.* = .{ .gpa = gpa, .mc_server = mc_server };
    self.net_manager = try NetworkManager.init(gpa, io, socket, self.netHandler());
    self.net_manager.chunkDataSendCounter = 0;
    return self;
}

pub fn deinit(self: *NetLoginHandler) void {
    if (!self.handed_over) self.net_manager.deinit();
    if (self.username) |name| self.gpa.free(name);
    if (self.packet1login.load(.acquire)) |packet| packet.base.release();
    self.gpa.destroy(self);
}

pub fn netHandler(self: *NetLoginHandler) NetHandler {
    const gen = struct {
        fn from(p: *anyopaque) *NetLoginHandler {
            return @ptrCast(@alignCast(p));
        }
        fn isServer(p: *anyopaque) bool {
            return from(p).isServerHandler();
        }
        // After login_error, Java's exception has already left the loop that reads the packets.
        fn register(p: *anyopaque, packet: *Packet) void {
            if (from(p).login_error == null) from(p).registerPacket(packet);
        }
        fn errorMessage(p: *anyopaque, reason: []const u8, args: []const []const u8) void {
            if (from(p).login_error == null) from(p).handleErrorMessage(reason, args);
        }
        fn login(p: *anyopaque, packet: *Packet1Login) void {
            if (from(p).login_error == null) from(p).handleLogin(packet);
        }
        fn handshake(p: *anyopaque, packet: *Packet2Handshake) void {
            if (from(p).login_error == null) from(p).handleHandshake(packet);
        }
        const vtable: NetHandler.VTable = .{
            .isServerHandler = isServer,
            .registerPacket = register,
            .handleErrorMessage = errorMessage,
            .handleLogin = login,
            .handleHandshake = handshake,
        };
    };
    return .{ .ptr = self, .vtable = &gen.vtable };
}

/// java: NetLoginHandler.tryLogin()V
pub fn tryLogin(self: *NetLoginHandler) !void {
    if (self.packet1login.load(.acquire)) |packet| {
        try self.doLogin(packet);
        self.packet1login.store(null, .release);
        packet.base.release();
    }

    const timer = self.login_timer;
    self.login_timer +%= 1;
    if (timer == 600) {
        self.kickUser("Took too long to log in");
    } else {
        self.net_manager.processReadPackets();
        if (self.login_error) |e| {
            self.login_error = null;
            return e;
        }
    }
}

/// java: NetLoginHandler.kickUser(Ljava/lang/String;)V
pub fn kickUser(self: *NetLoginHandler, reason: []const u8) void {
    self.tryKick(reason) catch |e| std.log.warn("kick: {t}", .{e});
}

fn tryKick(self: *NetLoginHandler, reason: []const u8) !void {
    var buf: [128]u8 = undefined;
    logf("Disconnecting {s}: {s}", .{ self.getUserAndIPString(&buf), reason });
    const packet = try Packet255KickDisconnect.initReason(self.gpa, reason);
    defer packet.base.release();
    try self.net_manager.addToSendQueue(&packet.base);
    try self.net_manager.func_28142_c();
    self.finished_processing = true;
}

fn logf(comptime fmt: []const u8, args: anytype) void {
    var buf: [512]u8 = undefined;
    logger(std.fmt.bufPrint(&buf, fmt, args) catch &buf);
}

/// java: NetLoginHandler.handleHandshake(LPacket2Handshake;)V
pub fn handleHandshake(self: *NetLoginHandler, _: *Packet2Handshake) void {
    var id: []const u8 = "-";
    if (self.mc_server.online_mode) {
        if (rand == null) rand = java.Random.initUnseeded();
        const text = std.fmt.bufPrint(&self.server_id_buffer, "{x}", .{@as(u64, @bitCast(rand.?.nextLong()))}) catch unreachable;
        self.server_id_length = text.len;
        id = text;
    }
    const packet = Packet2Handshake.initUsername(self.gpa, id) catch @panic("OOM");
    defer packet.base.release();
    self.net_manager.addToSendQueue(&packet.base) catch @panic("OOM");
}

/// java: NetLoginHandler.handleLogin(LPacket1Login;)V
pub fn handleLogin(self: *NetLoginHandler, packet: *Packet1Login) void {
    const name = self.gpa.dupe(u8, packet.username.?) catch @panic("OOM");
    if (self.username) |old| self.gpa.free(old);
    self.username = name;
    if (packet.protocol_version != 14) {
        if (packet.protocol_version > 14) {
            self.kickUser("Outdated server!");
        } else {
            self.kickUser("Outdated client!");
        }
    } else {
        if (!self.mc_server.online_mode) {
            self.doLogin(packet) catch |e| {
                self.login_error = e;
            };
        } else if (verify_login) |verify| {
            verify(self, packet);
        } else {
            self.kickUser("Failed to verify username!");
        }
    }
}

/// java: NetLoginHandler.doLogin(LPacket1Login;)V
pub fn doLogin(self: *NetLoginHandler, packet: *Packet1Login) !void {
    const server = self.mc_server;
    const config = server.config_manager.?;
    if (try config.login(self, packet.username.?)) |player| {
        try config.readPlayerDataFromFile(player);
        player.setWorld(&server.getWorldManager(player.base.dimension).base);
        const entity = oop.cast(Entity, &player.base);
        {
            const x = try java.FloatingDecimal.toString(self.gpa, entity.pos_x);
            defer self.gpa.free(x);
            const y = try java.FloatingDecimal.toString(self.gpa, entity.pos_y);
            defer self.gpa.free(y);
            const z = try java.FloatingDecimal.toString(self.gpa, entity.pos_z);
            defer self.gpa.free(z);
            var buf: [128]u8 = undefined;
            logf("{s} logged in with entity id {d} at ({s}, {s}, {s})", .{ self.getUserAndIPString(&buf), entity.entity_id, x, y, z });
        }
        const world = server.getWorldManager(player.base.dimension);
        const spawn = world.base.getSpawnPoint();
        const handler = try server.newNetServerHandler(self.net_manager, player);
        self.handed_over = true;
        const net = handler.handle();
        try sendTo(net, try Packet1Login.initServer(self.gpa, "", entity.entity_id, world.base.getRandomSeed(), @truncate(world.base.worldProvider().world_type)));
        try sendTo(net, try Packet6SpawnPosition.initPosition(self.gpa, spawn.x, spawn.y, spawn.z));
        try config.func_28170_a(player, world);
        {
            const message = try std.fmt.allocPrint(self.gpa, "\u{00a7}e{s} joined the game.", .{player.base.username});
            defer self.gpa.free(message);
            const chat = try Packet3Chat.initMessage(self.gpa, message);
            defer chat.base.release();
            try config.sendPacketToAllPlayers(&chat.base);
        }
        try config.playerLoggedIn(player);
        try net.teleportTo(entity.pos_x, entity.pos_y, entity.pos_z, entity.rotation_yaw, entity.rotation_pitch);
        try server.network_server.?.addPlayer(handler);
        try sendTo(net, try Packet4UpdateTime.initTime(self.gpa, world.base.getWorldTime()));
        try player.func_20057_k();
    }

    self.finished_processing = true;
}

// Takes over the reference of a new packet.
fn sendTo(net: anytype, packet: anytype) !void {
    defer packet.base.release();
    try net.sendPacket(&packet.base);
}

/// java: NetLoginHandler.handleErrorMessage(Ljava/lang/String;[Ljava/lang/Object;)V
pub fn handleErrorMessage(self: *NetLoginHandler, _: []const u8, _: []const []const u8) void {
    var buf: [128]u8 = undefined;
    logf("{s} lost connection", .{self.getUserAndIPString(&buf)});
    self.finished_processing = true;
}

/// java: NetLoginHandler.registerPacket(LPacket;)V
pub fn registerPacket(self: *NetLoginHandler, _: *Packet) void {
    self.kickUser("Protocol error");
}

// `netManager.getRemoteAddress().toString()` of an accepted socket, whose host name is unresolved.
pub fn getRemoteAddressText(self: *const NetLoginHandler, buf: *[64]u8) []const u8 {
    var w: std.Io.Writer = .fixed(buf);
    switch (self.net_manager.getRemoteAddress().?) {
        .ip4 => |a| w.print("/{d}.{d}.{d}.{d}:{d}", .{ a.bytes[0], a.bytes[1], a.bytes[2], a.bytes[3], a.port }) catch unreachable,
        .ip6 => |a| {
            for (0..8) |i| {
                w.print("{s}{x}", .{ if (i == 0) "/" else ":", std.mem.readInt(u16, a.bytes[i * 2 ..][0..2], .big) }) catch unreachable;
            }
            w.print(":{d}", .{a.port}) catch unreachable;
        },
    }
    return w.buffered();
}

/// java: NetLoginHandler.getUserAndIPString()Ljava/lang/String;
/// A name too long for `buf` is cut.
pub fn getUserAndIPString(self: *const NetLoginHandler, buf: *[128]u8) []const u8 {
    var address_buf: [64]u8 = undefined;
    const address = self.getRemoteAddressText(&address_buf);
    var w: std.Io.Writer = .fixed(buf);
    if (self.username) |name| {
        w.print("{s} [{s}]", .{ name, address }) catch {};
    } else {
        w.writeAll(address) catch {};
    }
    return w.buffered();
}

/// java: NetLoginHandler.isServerHandler()Z
pub fn isServerHandler(_: *const NetLoginHandler) bool {
    return true;
}

/// java: NetLoginHandler.getServerId(LNetLoginHandler;)Ljava/lang/String;
pub fn getServerId(self: *const NetLoginHandler) []const u8 {
    return self.server_id_buffer[0..self.server_id_length];
}

/// java: NetLoginHandler.setLoginPacket(LNetLoginHandler;LPacket1Login;)LPacket1Login;
pub fn setLoginPacket(self: *NetLoginHandler, packet: *Packet1Login) *Packet1Login {
    packet.base.retain();
    if (self.packet1login.swap(packet, .acq_rel)) |old| old.base.release();
    return packet;
}

// Nothing runs a server yet, so this is what makes the compiler see its parts.
test "the parts that need a running server compile" {
    _ = &init;
    _ = &doLogin;
    _ = &tryLogin;
    _ = &deinit;
    _ = &handleLogin;
    _ = &handleHandshake;
    _ = &setLoginPacket;
    _ = &getServerId;
    _ = &MinecraftServer.startServer;
    _ = &MinecraftServer.deinit;
    _ = &@import("NetworkListenThread.zig").handleNetworkListenThread;
    _ = &@import("../world/WorldServerMulti.zig").init;
}
