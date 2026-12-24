const std = @import("std");

pub const NetHandler = @import("NetHandler.zig");
pub const Packet = @import("Packet.zig");

const NetworkManager = @This();

const Queue = std.ArrayList(*Packet);

pub var numReadThreads: std.atomic.Value(i32) = .init(0);
pub var numWriteThreads: std.atomic.Value(i32) = .init(0);
/// java: NetworkManager.<clinit>()V
pub var field_28145_d: [256]i32 = @splat(0);
pub var field_28144_e: [256]i32 = @splat(0);

// Java's Socket.setSoTimeout.
const read_timeout_millis = 30000;

gpa: std.mem.Allocator,
io: std.Io,
send_queue_lock: std.Io.Mutex = .init,
read_lock: std.Io.Mutex = .init,
shutdown_lock: std.Io.Mutex = .init,
network_socket: ?std.Io.net.Stream = null,
remote_socket_address: ?std.Io.net.IpAddress = null,
socket_input_stream: std.atomic.Value(?*std.Io.Reader),
socket_output_stream: std.atomic.Value(?*std.Io.Writer),
is_running: std.atomic.Value(bool) = .init(true),
read_packets: Queue = .empty,
data_packets: Queue = .empty,
chunk_data_packets: Queue = .empty,
net_handler: NetHandler,
is_server_terminating: std.atomic.Value(bool) = .init(false),
write_thread: ?std.Thread = null,
read_thread: ?std.Thread = null,
close_thread: ?std.Thread = null,
read_interrupt: std.Io.Event = .unset,
write_interrupt: std.Io.Event = .unset,
destroyed: std.Io.Event = .unset,
is_terminating: std.atomic.Value(bool) = .init(false),
termination_reason: []const u8 = "",
field_20101_t: []const []const u8 = &.{},
// Every shutdown in b1.7.3 has at most one argument.
argument: [1][]const u8 = undefined,
argument_text: [128]u8 = undefined,
time_since_last_read: i32 = 0,
send_queue_byte_length: i32 = 0,
chunkDataSendCounter: i32 = 0,
field_20100_w: i32 = 50,
read_started_millis: std.atomic.Value(i64) = .init(0),
stream_reader: std.Io.net.Stream.Reader = undefined,
stream_writer: std.Io.net.Stream.Writer = undefined,
read_buffer: [4096]u8 = undefined,
write_buffer: [5120]u8 = undefined,

/// A manager over two streams, with no socket and no threads.
pub fn initStreams(gpa: std.mem.Allocator, io: std.Io, in: *std.Io.Reader, out: *std.Io.Writer, handler: NetHandler) !*NetworkManager {
    const self = try gpa.create(NetworkManager);
    self.* = .{
        .gpa = gpa,
        .io = io,
        .socket_input_stream = .init(in),
        .socket_output_stream = .init(out),
        .net_handler = handler,
    };
    return self;
}

/// java: NetworkManager.<init>(Ljava/net/Socket;Ljava/lang/String;LNetHandler;)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, socket: std.Io.net.Stream, handler: NetHandler) !*NetworkManager {
    const self = try gpa.create(NetworkManager);
    errdefer gpa.destroy(self);
    self.* = .{
        .gpa = gpa,
        .io = io,
        .network_socket = socket,
        // The peer for an accepted socket, which is the only side that asks.
        .remote_socket_address = socket.socket.address,
        .socket_input_stream = .init(null),
        .socket_output_stream = .init(null),
        .net_handler = handler,
    };
    self.stream_reader = socket.reader(io, &self.read_buffer);
    self.stream_writer = socket.writer(io, &self.write_buffer);
    self.socket_input_stream.store(&self.stream_reader.interface, .release);
    self.socket_output_stream.store(&self.stream_writer.interface, .release);
    self.read_thread = try std.Thread.spawn(.{}, readLoop, .{self});
    errdefer {
        self.is_running.store(false, .release);
        socket.shutdown(io, .both) catch {};
        self.wakeThreads();
        self.read_thread.?.join();
    }
    self.write_thread = try std.Thread.spawn(.{}, writeLoop, .{self});
    return self;
}

/// Joins the threads and frees the manager. Must not be called from one of them.
pub fn deinit(self: *NetworkManager) void {
    const gpa = self.gpa;
    const io = self.io;
    self.destroyed.set(io);
    if (self.close_thread) |t| t.join();
    self.is_running.store(false, .release);
    if (self.network_socket) |s| s.shutdown(io, .both) catch {};
    self.wakeThreads();
    if (self.read_thread) |t| t.join();
    if (self.write_thread) |t| t.join();
    if (self.network_socket) |s| s.close(io);
    for ([_]*Queue{ &self.read_packets, &self.data_packets, &self.chunk_data_packets }) |queue| {
        for (queue.items) |packet| packet.release();
        queue.deinit(gpa);
    }
    gpa.destroy(self);
}

fn currentTimeMillis(io: std.Io) i64 {
    return @intCast(@divFloor(std.Io.Clock.now(.real, io).nanoseconds, std.time.ns_per_ms));
}

/// java: NetworkManager.setNetHandler(LNetHandler;)V
pub fn setNetHandler(self: *NetworkManager, handler: NetHandler) void {
    self.net_handler = handler;
}

/// java: NetworkManager.addToSendQueue(LPacket;)V
/// The queue takes its own reference; the caller keeps theirs.
pub fn addToSendQueue(self: *NetworkManager, packet: *Packet) !void {
    if (!self.is_server_terminating.load(.acquire)) {
        self.send_queue_lock.lockUncancelable(self.io);
        defer self.send_queue_lock.unlock(self.io);
        const queue = if (packet.is_chunk_data_packet) &self.chunk_data_packets else &self.data_packets;
        try queue.ensureUnusedCapacity(self.gpa, 1);
        self.send_queue_byte_length +%= packet.getPacketSize() +% 1;
        packet.retain();
        queue.appendAssumeCapacity(packet);
    }
}

fn isDue(self: *NetworkManager, queue: *Queue) bool {
    self.send_queue_lock.lockUncancelable(self.io);
    defer self.send_queue_lock.unlock(self.io);
    return queue.items.len != 0 and (self.chunkDataSendCounter == 0 or
        currentTimeMillis(self.io) -% queue.items[0].creation_time_millis >= self.chunkDataSendCounter);
}

fn writeFirst(self: *NetworkManager, queue: *Queue) !void {
    const packet = blk: {
        self.send_queue_lock.lockUncancelable(self.io);
        defer self.send_queue_lock.unlock(self.io);
        const first = queue.orderedRemove(0);
        self.send_queue_byte_length -%= first.getPacketSize() +% 1;
        break :blk first;
    };
    defer packet.release();
    const out = self.socket_output_stream.load(.acquire) orelse return error.StreamClosed;
    try Packet.writePacket(packet, out);
    const id: usize = @intCast(packet.getPacketId());
    _ = @atomicRmw(i32, &field_28144_e[id], .Add, packet.getPacketSize() +% 1, .monotonic);
}

/// java: NetworkManager.sendPacket()Z
fn sendPacket(self: *NetworkManager) bool {
    return self.trySendPacket() catch |e| {
        if (!self.is_terminating.load(.acquire)) self.onNetworkError(e);
        return false;
    };
}

fn trySendPacket(self: *NetworkManager) !bool {
    var sent = false;
    if (self.isDue(&self.data_packets)) {
        try self.writeFirst(&self.data_packets);
        sent = true;
    }
    const delay = self.field_20100_w;
    self.field_20100_w -%= 1;
    if (delay <= 0 and self.isDue(&self.chunk_data_packets)) {
        try self.writeFirst(&self.chunk_data_packets);
        self.field_20100_w = 0;
        sent = true;
    }
    return sent;
}

/// java: NetworkManager.wakeThreads()V
pub fn wakeThreads(self: *NetworkManager) void {
    self.read_interrupt.set(self.io);
    self.write_interrupt.set(self.io);
}

/// java: NetworkManager.readPacket()Z
fn readPacket(self: *NetworkManager) bool {
    return self.tryReadPacket() catch |e| {
        if (!self.is_terminating.load(.acquire)) self.onNetworkError(e);
        return false;
    };
}

fn tryReadPacket(self: *NetworkManager) !bool {
    var got = false;
    const in = self.socket_input_stream.load(.acquire) orelse return error.StreamClosed;
    self.read_started_millis.store(currentTimeMillis(self.io), .release);
    defer self.read_started_millis.store(0, .release);
    if (try Packet.readPacket(self.gpa, in, self.net_handler.isServerHandler())) |packet| {
        errdefer packet.release();
        const id: usize = @intCast(packet.getPacketId());
        _ = @atomicRmw(i32, &field_28145_d[id], .Add, packet.getPacketSize() +% 1, .monotonic);
        self.read_lock.lockUncancelable(self.io);
        defer self.read_lock.unlock(self.io);
        try self.read_packets.append(self.gpa, packet);
        got = true;
    } else {
        self.networkShutdown("disconnect.endOfStream", &.{});
    }
    return got;
}

/// java: NetworkManager.onNetworkError(Ljava/lang/Exception;)V
fn onNetworkError(self: *NetworkManager, e: anyerror) void {
    std.log.warn("network: {t}", .{e});
    var buf: [128]u8 = undefined;
    const text = std.fmt.bufPrint(&buf, "Internal exception: {t}", .{e}) catch "Internal exception";
    self.networkShutdown("disconnect.genericReason", &.{text});
}

/// java: NetworkManager.networkShutdown(Ljava/lang/String;[Ljava/lang/Object;)V
/// `reason` must be a literal; the arguments are copied.
pub fn networkShutdown(self: *NetworkManager, reason: []const u8, args: []const []const u8) void {
    self.shutdown_lock.lockUncancelable(self.io);
    defer self.shutdown_lock.unlock(self.io);
    if (self.is_running.load(.acquire)) {
        self.is_terminating.store(true, .release);
        self.termination_reason = reason;
        std.debug.assert(args.len <= 1);
        for (args, 0..) |arg, i| {
            const len = @min(arg.len, self.argument_text.len);
            @memcpy(self.argument_text[0..len], arg[0..len]);
            self.argument[i] = self.argument_text[0..len];
        }
        self.field_20101_t = self.argument[0..args.len];
        self.is_running.store(false, .release);
        self.socket_input_stream.store(null, .release);
        self.socket_output_stream.store(null, .release);
        // Unblocks both threads; the handle is closed once they are joined.
        if (self.network_socket) |s| s.shutdown(self.io, .both) catch {};
    }
}

/// java: NetworkManager.processReadPackets()V
pub fn processReadPackets(self: *NetworkManager) void {
    if (self.sendQueueByteLength() > 1048576) self.networkShutdown("disconnect.overflow", &.{});
    if (self.readPacketsIsEmpty()) {
        const idle = self.time_since_last_read;
        self.time_since_last_read +%= 1;
        if (idle == 1200) self.networkShutdown("disconnect.timeout", &.{});
    } else {
        self.time_since_last_read = 0;
    }
    var left: i32 = 100;
    while (!self.readPacketsIsEmpty()) {
        const more = left >= 0;
        left -= 1;
        if (!more) break;
        const packet = blk: {
            self.read_lock.lockUncancelable(self.io);
            defer self.read_lock.unlock(self.io);
            break :blk self.read_packets.orderedRemove(0);
        };
        defer packet.release();
        packet.processPacket(self.net_handler);
    }
    self.wakeThreads();
    if (self.is_terminating.load(.acquire) and self.readPacketsIsEmpty()) {
        self.shutdown_lock.lockUncancelable(self.io);
        const reason = self.termination_reason;
        const args = self.field_20101_t;
        self.shutdown_lock.unlock(self.io);
        self.net_handler.handleErrorMessage(reason, args);
    }
}

fn sendQueueByteLength(self: *NetworkManager) i32 {
    self.send_queue_lock.lockUncancelable(self.io);
    defer self.send_queue_lock.unlock(self.io);
    return self.send_queue_byte_length;
}

fn readPacketsIsEmpty(self: *NetworkManager) bool {
    self.read_lock.lockUncancelable(self.io);
    defer self.read_lock.unlock(self.io);
    return self.read_packets.items.len == 0;
}

/// java: NetworkManager.func_28142_c()V
pub fn func_28142_c(self: *NetworkManager) !void {
    self.wakeThreads();
    self.is_server_terminating.store(true, .release);
    self.read_interrupt.set(self.io);
    if (self.close_thread == null) self.close_thread = try std.Thread.spawn(.{}, closeConnection, .{self});
}

/// java: NetworkManager.getNumChunkDataPackets()I
pub fn getNumChunkDataPackets(self: *NetworkManager) i32 {
    self.send_queue_lock.lockUncancelable(self.io);
    defer self.send_queue_lock.unlock(self.io);
    return @intCast(self.chunk_data_packets.items.len);
}

/// java: NetworkManager.getRemoteAddress()Ljava/net/SocketAddress;
pub fn getRemoteAddress(self: *const NetworkManager) ?std.Io.net.IpAddress {
    return self.remote_socket_address;
}

/// java: NetworkManager.isRunning(LNetworkManager;)Z
pub fn isRunning(self: *const NetworkManager) bool {
    return self.is_running.load(.acquire);
}

/// java: NetworkManager.isServerTerminating(LNetworkManager;)Z
pub fn isServerTerminating(self: *const NetworkManager) bool {
    return self.is_server_terminating.load(.acquire);
}

/// java: NetworkManager.readNetworkPacket(LNetworkManager;)Z
pub fn readNetworkPacket(self: *NetworkManager) bool {
    return self.readPacket();
}

/// java: NetworkManager.sendNetworkPacket(LNetworkManager;)Z
pub fn sendNetworkPacket(self: *NetworkManager) bool {
    return self.sendPacket();
}

/// java: NetworkManager.func_28140_f(LNetworkManager;)Ljava/io/DataOutputStream;
pub fn func_28140_f(self: *const NetworkManager) ?*std.Io.Writer {
    return self.socket_output_stream.load(.acquire);
}

/// java: NetworkManager.func_28138_e(LNetworkManager;)Z
pub fn func_28138_e(self: *const NetworkManager) bool {
    return self.is_terminating.load(.acquire);
}

/// java: NetworkManager.func_30005_a(LNetworkManager;Ljava/lang/Exception;)V
pub fn func_30005_a(self: *NetworkManager, e: anyerror) void {
    self.onNetworkError(e);
}

/// java: NetworkManager.getReadThread(LNetworkManager;)Ljava/lang/Thread;
pub fn getReadThread(self: *const NetworkManager) ?std.Thread {
    return self.read_thread;
}

/// java: NetworkManager.getWriteThread(LNetworkManager;)Ljava/lang/Thread;
pub fn getWriteThread(self: *const NetworkManager) ?std.Thread {
    return self.write_thread;
}

fn millis(ms: i64) std.Io.Timeout {
    return .{ .duration = .{ .raw = .fromMilliseconds(ms), .clock = .awake } };
}

// Thread.sleep that wakeThreads interrupts, also when it was called before the sleep.
fn sleep(self: *NetworkManager, interrupt: *std.Io.Event) void {
    interrupt.waitTimeout(self.io, millis(100)) catch return;
    interrupt.reset();
}

// NetworkReaderThread.run
fn readLoop(self: *NetworkManager) void {
    _ = numReadThreads.fetchAdd(1, .monotonic);
    defer _ = numReadThreads.fetchSub(1, .monotonic);
    while (self.isRunning() and !self.isServerTerminating()) {
        while (self.readNetworkPacket()) {}
        self.sleep(&self.read_interrupt);
    }
}

// NetworkWriterThread.run
fn writeLoop(self: *NetworkManager) void {
    _ = numWriteThreads.fetchAdd(1, .monotonic);
    defer _ = numWriteThreads.fetchSub(1, .monotonic);
    while (self.isRunning()) {
        while (self.sendNetworkPacket()) {}
        self.sleep(&self.write_interrupt);
        if (self.func_28140_f()) |out| out.flush() catch |e| {
            if (!self.func_28138_e()) self.func_30005_a(e);
        };
        const started = self.read_started_millis.load(.acquire);
        if (started != 0 and currentTimeMillis(self.io) -% started >= read_timeout_millis and !self.func_28138_e()) {
            self.func_30005_a(error.SocketTimeoutException);
        }
    }
}

// ThreadCloseConnection.run, ThreadMonitorConnection.run on the server
fn closeConnection(self: *NetworkManager) void {
    if (self.destroyed.waitTimeout(self.io, millis(2000))) return else |_| {}
    if (self.isRunning()) {
        self.write_interrupt.set(self.io);
        self.networkShutdown("disconnect.closed", &.{});
    }
}

test "the threads of a connection notice the other end closing" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    const Handler = struct {
        reason: []const u8 = "",
        fn isServer(_: *anyopaque) bool {
            return true;
        }
        fn onError(ptr: *anyopaque, reason: []const u8, _: []const []const u8) void {
            const handler: *@This() = @ptrCast(@alignCast(ptr));
            handler.reason = reason;
        }
        fn read(_: std.mem.Allocator, r: *std.Io.Reader, _: bool) anyerror!?*Packet {
            _ = r.takeByte() catch |e| return if (e == error.EndOfStream) null else e;
            return error.BadPacketId;
        }
    };
    var handler: Handler = .{};
    Packet.read_hook = Handler.read;
    defer Packet.read_hook = null;

    var address: std.Io.net.IpAddress = .{ .ip4 = .loopback(0) };
    var listener = try address.listen(io, .{});
    defer listener.deinit(io);
    const client = try listener.socket.address.connect(io, .{ .mode = .stream });
    const accepted = try listener.accept(io);
    const manager = try NetworkManager.init(gpa, io, accepted, .{
        .ptr = &handler,
        .vtable = &.{ .isServerHandler = Handler.isServer, .handleErrorMessage = Handler.onError },
    });
    defer manager.deinit();
    client.close(io);

    var tries: usize = 0;
    while (manager.isRunning() and tries < 500) : (tries += 1) {
        try std.Io.sleep(io, .fromMilliseconds(10), .awake);
    }
    manager.processReadPackets();
    try std.testing.expectEqualStrings("disconnect.endOfStream", handler.reason);
}
