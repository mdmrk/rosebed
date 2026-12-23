const std = @import("std");

const PropertyManager = @import("../util/PropertyManager.zig");

const NetworkListenThread = @This();

/// java: NetworkListenThread.<clinit>()V
pub var logger: PropertyManager.Logger = .{ .name = "Minecraft" };

server_socket: ?*anyopaque = null,
network_accept_thread: ?*anyopaque = null,
field_973_b: bool = false,
field_977_f: i32 = 0,
pending_connections: std.ArrayList(*anyopaque) = .empty,
player_list: std.ArrayList(*anyopaque) = .empty,
mc_server: ?*anyopaque = null,
gpa: std.mem.Allocator = std.heap.page_allocator,

/// java: NetworkListenThread.<init>(LMinecraftServer;Ljava/net/InetAddress;I)V
pub fn init(self: *NetworkListenThread, mc_server: *anyopaque, _: *anyopaque, _: i32) !void {
    self.mc_server = mc_server;
    // TODO(port: NetworkListenThread)
    @panic("TODO(port: NetworkListenThread)");
}

pub fn deinit(self: *NetworkListenThread) void {
    self.pending_connections.deinit(self.gpa);
    self.player_list.deinit(self.gpa);
}

/// java: NetworkListenThread.addPlayer(LNetServerHandler;)V
pub fn addPlayer(self: *NetworkListenThread, handler: *anyopaque) !void {
    try self.player_list.append(self.gpa, handler);
}

/// java: NetworkListenThread.addPendingConnection(LNetLoginHandler;)V
pub fn addPendingConnection(self: *NetworkListenThread, handler: ?*anyopaque) !void {
    if (handler == null) {
        return error.IllegalArgumentException;
    }
    try self.pending_connections.append(self.gpa, handler.?);
}

/// java: NetworkListenThread.handleNetworkListenThread()V
pub fn handleNetworkListenThread(self: *NetworkListenThread) !void {
    var i: usize = 0;
    while (i < self.pending_connections.items.len) : (i += 1) {
        // TODO(port: server-2)
        @panic("TODO(port: server-2)");
    }
    i = 0;
    while (i < self.player_list.items.len) : (i += 1) {
        // TODO(port: NetServerHandler)
        @panic("TODO(port: NetServerHandler)");
    }
}

/// java: NetworkListenThread.func_713_a(LNetworkListenThread;)Ljava/net/ServerSocket;
pub fn func_713_a(self: *NetworkListenThread) ?*anyopaque {
    return self.server_socket;
}

/// java: NetworkListenThread.func_712_b(LNetworkListenThread;)I
pub fn func_712_b(self: *NetworkListenThread) i32 {
    const result = self.field_977_f;
    self.field_977_f +%= 1;
    return result;
}

/// java: NetworkListenThread.func_716_a(LNetworkListenThread;LNetLoginHandler;)V
pub fn func_716_a(self: *NetworkListenThread, handler: *anyopaque) !void {
    try self.addPendingConnection(handler);
}
