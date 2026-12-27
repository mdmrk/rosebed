const builtin = @import("builtin");
const std = @import("std");

const MinecraftServer = @import("../server/MinecraftServer.zig");
const NetLoginHandler = @import("NetLoginHandler.zig");
const NetServerHandler = @import("NetServerHandler.zig");

const NetworkListenThread = @This();

const IpAddress = std.Io.net.IpAddress;

gpa: std.mem.Allocator,
io: std.Io,
server_socket: std.Io.net.Server,
network_accept_thread: ?std.Thread = null,
field_973_b: std.atomic.Value(bool) = .init(false),
field_977_f: i32 = 0,
// Java shares the list between both threads unguarded, which would corrupt memory here.
pending_lock: std.Io.Mutex = .init,
pending_connections: std.ArrayList(*NetLoginHandler) = .empty,
finished_logins: std.ArrayList(*NetLoginHandler) = .empty,
player_list: std.ArrayList(*NetServerHandler) = .empty,
finished_players: std.ArrayList(*NetServerHandler) = .empty,
mc_server: *MinecraftServer,

/// java: NetworkListenThread.<init>(LMinecraftServer;Ljava/net/InetAddress;I)V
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
        .server_socket = try listen(io, address),
    };
    errdefer self.server_socket.deinit(io);
    self.field_973_b.store(true, .release);
    self.network_accept_thread = try std.Thread.spawn(.{}, acceptLoop, .{self});
    return self;
}

const backlog = 50;

const windows = builtin.os.tag == .windows;

const winsock = struct {
    const fd_t = std.posix.fd_t;
    extern "ws2_32" fn WSAStartup(version: u16, data: *align(8) [512]u8) callconv(.winapi) c_int;
    extern "ws2_32" fn WSAGetLastError() callconv(.winapi) c_int;
    extern "ws2_32" fn closesocket(fd: fd_t) callconv(.winapi) c_int;
    extern "ws2_32" fn socket(family: c_int, kind: c_int, protocol: c_int) callconv(.winapi) isize;
    extern "ws2_32" fn setsockopt(fd: fd_t, level: c_int, name: c_int, value: *const anyopaque, len: c_int) callconv(.winapi) c_int;
    extern "ws2_32" fn bind(fd: fd_t, name: *const anyopaque, len: c_int) callconv(.winapi) c_int;
    extern "ws2_32" fn getsockname(fd: fd_t, name: *anyopaque, len: *c_int) callconv(.winapi) c_int;
    extern "ws2_32" fn listen(fd: fd_t, count: c_int) callconv(.winapi) c_int;
    const close = closesocket;
};

// What ServerSocket does. With std.Io a second server starts on the port of the first: its reuse_address also sets
// SO_REUSEPORT, and on Windows it always shares the port. Java's only passes over connections that linger.
fn listen(io: std.Io, address: IpAddress) !std.Io.net.Server {
    if (builtin.os.tag == .emscripten) return address.listen(io, .{ .kernel_backlog = backlog });
    const posix = std.posix;
    const system = if (windows) winsock else posix.system;
    if (windows) {
        var data: [512]u8 align(8) = undefined;
        if (winsock.WSAStartup(0x0202, &data) != 0) return error.NetworkDown;
    }
    const cloexec = if (builtin.os.tag == .linux) posix.SOCK.CLOEXEC else 0;
    const opened = try call(system.socket(if (address == .ip4) posix.AF.INET else posix.AF.INET6, posix.SOCK.STREAM | cloexec, 0));
    const fd: posix.fd_t = if (windows) @ptrFromInt(opened) else @intCast(opened);
    errdefer _ = system.close(fd);
    const on: c_int = 1;
    const exclusive_address_use = -5;
    _ = try call(system.setsockopt(fd, posix.SOL.SOCKET, if (windows) exclusive_address_use else posix.SO.REUSEADDR, @ptrCast(&on), @sizeOf(c_int)));
    var bound = address;
    switch (bound) {
        .ip4 => |*a| {
            var name: posix.sockaddr.in = .{ .port = std.mem.nativeToBig(u16, a.port), .addr = @bitCast(a.bytes) };
            var len: if (windows) c_int else posix.socklen_t = @sizeOf(posix.sockaddr.in);
            _ = try call(system.bind(fd, @ptrCast(&name), len));
            _ = try call(system.getsockname(fd, @ptrCast(&name), &len));
            a.port = std.mem.bigToNative(u16, name.port);
        },
        .ip6 => |*a| {
            var name: posix.sockaddr.in6 = .{ .port = std.mem.nativeToBig(u16, a.port), .flowinfo = a.flow, .addr = a.bytes, .scope_id = a.interface.index };
            var len: if (windows) c_int else posix.socklen_t = @sizeOf(posix.sockaddr.in6);
            _ = try call(system.bind(fd, @ptrCast(&name), len));
            _ = try call(system.getsockname(fd, @ptrCast(&name), &len));
            a.port = std.mem.bigToNative(u16, name.port);
        },
    }
    _ = try call(system.listen(fd, backlog));
    return .{ .socket = .{ .handle = fd, .address = bound }, .options = if (windows) .{ .mode = .stream, .protocol = .tcp } else {} };
}

fn call(result: anytype) !usize {
    if (windows) return if (result != -1) @intCast(result) else switch (winsock.WSAGetLastError()) {
        10048 => error.AddressInUse,
        10049 => error.AddressUnavailable,
        10013 => error.AccessDenied,
        else => error.Unexpected,
    };
    return switch (std.posix.errno(result)) {
        .SUCCESS => @intCast(result),
        .ADDRINUSE => error.AddressInUse,
        .ADDRNOTAVAIL => error.AddressUnavailable,
        .ACCES, .PERM => error.AccessDenied,
        else => |e| std.posix.unexpectedErrno(e),
    };
}

pub fn deinit(self: *NetworkListenThread) void {
    const io = self.io;
    self.field_973_b.store(false, .release);
    if (self.network_accept_thread) |thread| {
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
    for (self.pending_connections.items) |login| login.deinit();
    self.pending_connections.deinit(self.gpa);
    for (self.finished_logins.items) |login| login.deinit();
    self.finished_logins.deinit(self.gpa);
    for (self.player_list.items) |handler| handler.deinit();
    self.player_list.deinit(self.gpa);
    for (self.finished_players.items) |handler| handler.deinit();
    self.finished_players.deinit(self.gpa);
    self.gpa.destroy(self);
}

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
            const login = NetLoginHandler.init(self.gpa, io, self.mc_server, socket, text) catch |e| {
                std.log.warn("login: {t}", .{e});
                socket.close(io);
                continue;
            };
            self.func_716_a(login) catch |e| std.log.warn("login: {t}", .{e});
        }
    }
}

/// java: NetworkListenThread.addPlayer(LNetServerHandler;)V
pub fn addPlayer(self: *NetworkListenThread, handler: *NetServerHandler) !void {
    try self.player_list.append(self.gpa, handler);
}

/// java: NetworkListenThread.addPendingConnection(LNetLoginHandler;)V
fn addPendingConnection(self: *NetworkListenThread, handler: *NetLoginHandler) !void {
    self.pending_lock.lockUncancelable(self.io);
    defer self.pending_lock.unlock(self.io);
    try self.pending_connections.append(self.gpa, handler);
}

fn pendingAt(self: *NetworkListenThread, index: usize) ?*NetLoginHandler {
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
        login.tryLogin() catch |e| {
            login.kickUser("Internal server error");
            std.log.warn("Failed to handle packet: {t}", .{e});
        };

        const finished = login.finished_processing;
        if (finished) {
            self.removePending(i);
            self.finished_logins.append(self.gpa, login) catch @panic("OOM");
        }

        login.net_manager.wakeThreads();
        if (!finished) i += 1;
    }

    i = 0;
    while (i < self.player_list.items.len) {
        const player = self.player_list.items[i];
        player.handlePackets() catch |e| {
            std.log.warn("Failed to handle packet: {t}", .{e});
            player.kickPlayer("Internal server error") catch |k| std.log.warn("kick: {t}", .{k});
        };

        const closed = player.connection_closed;
        if (closed) {
            _ = self.player_list.orderedRemove(i);
            self.finished_players.append(self.gpa, player) catch @panic("OOM");
        }

        player.net_manager.wakeThreads();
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
pub fn func_716_a(self: *NetworkListenThread, handler: *NetLoginHandler) !void {
    try self.addPendingConnection(handler);
}

test "the accept thread stops with the listener, and no other has its port meanwhile" {
    var server: MinecraftServer = .{};
    for ([_]IpAddress{ .{ .ip4 = .loopback(0) }, .{ .ip6 = .loopback(0) } }) |loopback| {
        const listener = init(std.testing.allocator, std.testing.io, &server, loopback, 0) catch |e| switch (e) {
            error.AddressUnavailable => continue,
            else => return e,
        };
        const port = listener.server_socket.socket.address.getPort();
        const second = init(std.testing.allocator, std.testing.io, &server, loopback, port);
        listener.deinit();
        try std.testing.expectError(error.AddressInUse, second);
        const again = try init(std.testing.allocator, std.testing.io, &server, loopback, port);
        again.deinit();
    }
}
