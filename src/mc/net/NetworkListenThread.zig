const std = @import("std");

const MinecraftServer = @import("../server/MinecraftServer.zig");
const NetworkManager = @import("NetworkManager.zig");

const NetworkListenThread = @This();

const IpAddress = std.Io.net.IpAddress;

// TODO(port: server-2)
pub const NetLoginHandler = struct {
    ptr: *anyopaque,
    vtable: *const VTable,

    pub const VTable = struct {
        tryLogin: *const fn (*anyopaque) anyerror!void,
        kickUser: *const fn (*anyopaque, []const u8) void,
        finishedProcessing: *const fn (*anyopaque) bool,
        netManager: *const fn (*anyopaque) *NetworkManager,
    };
};

// TODO(port: NetServerHandler)
pub const NetServerHandler = struct {
    ptr: *anyopaque,
    vtable: *const VTable,

    pub const VTable = struct {
        handlePackets: *const fn (*anyopaque) anyerror!void,
        kickPlayer: *const fn (*anyopaque, []const u8) void,
        connectionClosed: *const fn (*anyopaque) bool,
        netManager: *const fn (*anyopaque) *NetworkManager,
    };
};

gpa: std.mem.Allocator,
io: std.Io,
server_socket: std.Io.net.Server,
network_accept_thread: ?std.Thread = null,
field_973_b: std.atomic.Value(bool) = .init(false),
field_977_f: i32 = 0,
// Java shares the list between both threads unguarded, which would corrupt memory here.
pending_lock: std.Io.Mutex = .init,
pending_connections: std.ArrayList(NetLoginHandler) = .empty,
player_list: std.ArrayList(NetServerHandler) = .empty,
mc_server: *MinecraftServer,

/// java: NetworkListenThread.<init>(LMinecraftServer;Ljava/net/InetAddress;I)V
/// A null `ip` listens on every interface; the port of `ip` is ignored.
pub fn init(gpa: std.mem.Allocator, io: std.Io, mc_server: *MinecraftServer, ip: ?IpAddress, port: i32) !*NetworkListenThread {
    const self = try gpa.create(NetworkListenThread);
    errdefer gpa.destroy(self);
    const number = std.math.cast(u16, port) orelse return error.IllegalArgument;
    var address: IpAddress = ip orelse .{ .ip4 = .unspecified(number) };
    address.setPort(number);
    self.* = .{
        .gpa = gpa,
        .io = io,
        .mc_server = mc_server,
        .server_socket = try address.listen(io, .{ .reuse_address = true, .kernel_backlog = 50 }),
    };
    errdefer self.server_socket.deinit(io);
    self.field_973_b.store(true, .release);
    self.network_accept_thread = try std.Thread.spawn(.{}, acceptLoop, .{self});
    return self;
}

/// Stops the accept thread and frees the lists, not the handlers in them.
pub fn deinit(self: *NetworkListenThread) void {
    const io = self.io;
    self.field_973_b.store(false, .release);
    if (self.network_accept_thread) |thread| {
        // A connection is what wakes a blocked accept.
        var knock = self.server_socket.socket.address;
        switch (knock) {
            .ip4 => |a| if (std.mem.allEqual(u8, &a.bytes, 0)) {
                knock = .{ .ip4 = .loopback(a.port) };
            },
            .ip6 => {},
        }
        if (knock.connect(io, .{ .mode = .stream })) |stream| stream.close(io) else |_| {}
        thread.join();
    }
    self.server_socket.deinit(io);
    self.pending_connections.deinit(self.gpa);
    self.player_list.deinit(self.gpa);
    self.gpa.destroy(self);
}

/// The body of NetworkAcceptThread.run.
fn acceptLoop(self: *NetworkListenThread) void {
    const io = self.io;
    var last_seen: std.AutoHashMapUnmanaged([16]u8, i64) = .empty;
    defer last_seen.deinit(self.gpa);

    while (self.field_973_b.load(.acquire)) {
        const socket = self.func_713_a().accept(io) catch |e| {
            std.log.warn("accept: {t}", .{e});
            continue;
        };
        if (!self.field_973_b.load(.acquire)) {
            socket.close(io);
            break;
        }
        var key: [16]u8 = @splat(0);
        var local = false;
        switch (socket.socket.address) {
            .ip4 => |a| {
                @memcpy(key[0..4], &a.bytes);
                local = std.mem.eql(u8, &a.bytes, &.{ 127, 0, 0, 1 });
            },
            .ip6 => |a| key = a.bytes,
        }
        const now: i64 = @intCast(@divFloor(std.Io.Clock.now(.real, io).nanoseconds, std.time.ns_per_ms));
        const previous = last_seen.get(key);
        last_seen.put(self.gpa, key, now) catch {
            socket.close(io);
            continue;
        };
        if (previous != null and !local and now -% previous.? < 5000) {
            socket.close(io);
        } else {
            var name: [32]u8 = undefined;
            const text = std.fmt.bufPrint(&name, "Connection #{d}", .{self.func_712_b()}) catch unreachable;
            const login = self.newLoginHandler(socket, text) catch |e| {
                std.log.warn("login: {t}", .{e});
                socket.close(io);
                continue;
            };
            self.func_716_a(login) catch |e| std.log.warn("login: {t}", .{e});
        }
    }
}

fn newLoginHandler(self: *NetworkListenThread, socket: std.Io.net.Stream, name: []const u8) !NetLoginHandler {
    const hooks = self.mc_server.hooks orelse return error.NotPorted;
    const make = hooks.vtable.newLoginHandler orelse return error.NotPorted;
    return make(hooks.ptr, socket, name);
}

/// java: NetworkListenThread.addPlayer(LNetServerHandler;)V
pub fn addPlayer(self: *NetworkListenThread, handler: NetServerHandler) !void {
    try self.player_list.append(self.gpa, handler);
}

/// java: NetworkListenThread.addPendingConnection(LNetLoginHandler;)V
fn addPendingConnection(self: *NetworkListenThread, handler: NetLoginHandler) !void {
    self.pending_lock.lockUncancelable(self.io);
    defer self.pending_lock.unlock(self.io);
    try self.pending_connections.append(self.gpa, handler);
}

fn pendingAt(self: *NetworkListenThread, index: usize) ?NetLoginHandler {
    self.pending_lock.lockUncancelable(self.io);
    defer self.pending_lock.unlock(self.io);
    return if (index < self.pending_connections.items.len) self.pending_connections.items[index] else null;
}

fn removePending(self: *NetworkListenThread, index: usize) void {
    self.pending_lock.lockUncancelable(self.io);
    defer self.pending_lock.unlock(self.io);
    _ = self.pending_connections.orderedRemove(index);
}

/// java: NetworkListenThread.handleNetworkListenThread()V
pub fn handleNetworkListenThread(self: *NetworkListenThread) void {
    var i: usize = 0;
    while (self.pendingAt(i)) |login| {
        login.vtable.tryLogin(login.ptr) catch |e| {
            login.vtable.kickUser(login.ptr, "Internal server error");
            std.log.warn("Failed to handle packet: {t}", .{e});
        };

        const finished = login.vtable.finishedProcessing(login.ptr);
        if (finished) self.removePending(i);

        login.vtable.netManager(login.ptr).wakeThreads();
        if (!finished) i += 1;
    }

    i = 0;
    while (i < self.player_list.items.len) {
        const player = self.player_list.items[i];
        player.vtable.handlePackets(player.ptr) catch |e| {
            std.log.warn("Failed to handle packet: {t}", .{e});
            player.vtable.kickPlayer(player.ptr, "Internal server error");
        };

        const closed = player.vtable.connectionClosed(player.ptr);
        if (closed) _ = self.player_list.orderedRemove(i);

        player.vtable.netManager(player.ptr).wakeThreads();
        if (!closed) i += 1;
    }
}

/// java: NetworkListenThread.func_713_a(LNetworkListenThread;)Ljava/net/ServerSocket;
pub fn func_713_a(self: *NetworkListenThread) *std.Io.net.Server {
    return &self.server_socket;
}

/// java: NetworkListenThread.func_712_b(LNetworkListenThread;)I
pub fn func_712_b(self: *NetworkListenThread) i32 {
    const number = self.field_977_f;
    self.field_977_f +%= 1;
    return number;
}

/// java: NetworkListenThread.func_716_a(LNetworkListenThread;LNetLoginHandler;)V
pub fn func_716_a(self: *NetworkListenThread, handler: NetLoginHandler) !void {
    try self.addPendingConnection(handler);
}

test "the accept thread stops with the listener" {
    const refuse = struct {
        fn login(_: *anyopaque, _: std.Io.net.Stream, _: []const u8) anyerror!NetLoginHandler {
            return error.Refused;
        }
    };
    var context: u8 = 0;
    const loopback: IpAddress = .{ .ip4 = .loopback(0) };
    var server: MinecraftServer = .{ .hooks = .{ .ptr = &context, .vtable = &.{ .newLoginHandler = refuse.login } } };
    const listener = try init(std.testing.allocator, std.testing.io, &server, loopback, 0);
    listener.deinit();
}
