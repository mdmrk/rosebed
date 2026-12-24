const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Manager = mc.NetworkManager;
const Packet = Manager.Packet;
const NetHandler = Manager.NetHandler;

// Packet3Chat as the fixtures use it, until the packets are ported.
const Chat = struct {
    packet: Packet,
    len: usize,

    const vtable: Packet.VTable = .{
        .getPacketId = getPacketId,
        .getPacketSize = getPacketSize,
        .writePacketData = writePacketData,
        .processPacket = processPacket,
        .destroy = destroy,
    };

    fn create(len: usize) !*Chat {
        const self = try std.testing.allocator.create(Chat);
        self.* = .{ .packet = .{ .vtable = &vtable, .creation_time_millis = 0 }, .len = len };
        return self;
    }

    fn of(p: *Packet) *Chat {
        return @fieldParentPtr("packet", p);
    }

    fn getPacketId(_: *Packet) i32 {
        return 3;
    }

    fn getPacketSize(p: *Packet) i32 {
        return @intCast(of(p).len);
    }

    fn writePacketData(p: *Packet, w: *std.Io.Writer) anyerror!void {
        var text: [128]u8 = undefined;
        for (text[0..of(p).len], 0..) |*c, i| c.* = 'a' + @as(u8, @intCast(i % 26));
        try Packet.writeString(text[0..of(p).len], w);
    }

    fn processPacket(_: *Packet, handler: NetHandler) void {
        const h: *Handler = @ptrCast(@alignCast(handler.ptr));
        h.processed += 1;
    }

    fn destroy(p: *Packet) void {
        std.testing.allocator.destroy(of(p));
    }

    fn read(_: std.mem.Allocator, r: *std.Io.Reader, _: bool) anyerror!?*Packet {
        const id = r.takeByte() catch |e| return if (e == error.EndOfStream) null else e;
        if (id != 3) return error.BadPacketId;
        const len: usize = @intCast(try r.takeInt(i16, .big));
        try r.discardAll(len * 2);
        const chat = try create(len);
        return &chat.packet;
    }
};

const Handler = struct {
    processed: i32 = 0,
    reason: []const u8 = "-",
    args: i32 = 0,
    server: bool = true,

    fn isServerHandler(ptr: *anyopaque) bool {
        const self: *Handler = @ptrCast(@alignCast(ptr));
        return self.server;
    }

    fn handleErrorMessage(ptr: *anyopaque, reason: []const u8, args: []const []const u8) void {
        const self: *Handler = @ptrCast(@alignCast(ptr));
        self.reason = reason;
        self.args = @intCast(args.len);
    }

    fn interface(self: *Handler) NetHandler {
        return .{ .ptr = self, .vtable = &.{ .isServerHandler = isServerHandler, .handleErrorMessage = handleErrorMessage } };
    }
};

test "queues, delays, timeouts and shutdowns behave as in b1.7.3" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    Packet.read_hook = Chat.read;
    defer Packet.read_hook = null;

    var handler: Handler = .{};
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    var failing: std.Io.Writer = .failing;
    var empty: std.Io.Reader = .fixed("");
    var input: std.Io.Reader = .fixed("");
    var manager: ?*Manager = null;
    defer if (manager) |m| m.deinit();

    var it = fixture.iter(@embedFile("fixtures/NetworkManager.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            if (manager) |m| m.deinit();
            manager = null;
            handler = .{};
            out.clearRetainingCapacity();
            const sink = if (r.arg(bool, 0)) &failing else &out.writer;
            manager = try Manager.initStreams(gpa, io, &empty, sink, handler.interface());
            continue;
        }
        const m = manager.?;
        if (r.is("counter")) {
            m.chunkDataSendCounter = r.arg(i32, 0);
        } else if (r.is("add")) {
            const chat = try Chat.create(@intCast(r.arg(i32, 0)));
            defer chat.packet.release();
            chat.packet.is_chunk_data_packet = r.arg(bool, 1);
            chat.packet.creation_time_millis = r.arg(i64, 2);
            try m.addToSendQueue(&chat.packet);
            try r.expect(i32, 0, m.send_queue_byte_length);
        } else if (r.is("send")) {
            const before = Manager.field_28144_e[3];
            try r.expect(bool, 0, m.sendNetworkPacket());
            try r.expect(i32, 1, m.send_queue_byte_length);
            try r.expect(i32, 2, m.field_20100_w);
            try r.expect(i32, 3, Manager.field_28144_e[3] - before);
            try r.expectHashBytes(4, out.written());
            try r.expect(bool, 5, m.isRunning());
        } else if (r.is("serverTerminating")) {
            m.is_server_terminating.store(true, .release);
        } else if (r.is("process")) {
            handler.processed = 0;
            handler.reason = "-";
            handler.args = 0;
            for (0..@intCast(r.arg(i32, 0))) |_| m.processReadPackets();
            try r.expect(i32, 0, handler.processed);
            try r.expect(i32, 1, @intCast(m.read_packets.items.len));
            try r.expect(i32, 2, m.time_since_last_read);
            try r.expect(bool, 3, m.isRunning());
            try std.testing.expectEqualStrings(r.ret([]const u8, 4), handler.reason);
            try r.expect(i32, 5, handler.args);
        } else if (r.is("push")) {
            for (0..@intCast(r.arg(i32, 0))) |_| {
                const chat = try Chat.create(1);
                try m.read_packets.append(gpa, &chat.packet);
            }
        } else if (r.is("queueBytes")) {
            m.send_queue_byte_length = r.arg(i32, 0);
        } else if (r.is("shutdown")) {
            m.networkShutdown("disconnect.closed", &.{});
        } else if (r.is("shutdownAgain")) {
            m.networkShutdown("disconnect.other", &.{});
        } else if (r.is("read")) {
            const id = r.arg(i32, 0);
            const len: usize = @intCast(r.arg(i32, 1));
            var buf: [256]u8 = undefined;
            var w: std.Io.Writer = .fixed(&buf);
            if (id >= 0) {
                try w.writeByte(@intCast(id));
                var text: [128]u8 = undefined;
                @memset(text[0..len], 'a');
                try Packet.writeString(text[0..len], &w);
            }
            input = .fixed(w.buffered());
            handler.server = r.arg(bool, 2);
            m.socket_input_stream.store(&input, .release);
            const before = Manager.field_28145_d[3];
            try r.expect(bool, 0, m.readNetworkPacket());
            try r.expect(i32, 1, @intCast(m.read_packets.items.len));
            try r.expect(i32, 2, Manager.field_28145_d[3] - before);
            try r.expect(bool, 3, m.isRunning());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
