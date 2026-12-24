const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const Handler = mc.NetLoginHandler;
const gpa = std.testing.allocator;

var events: std.Io.Writer.Allocating = undefined;

fn note(comptime fmt: []const u8, args: anytype) void {
    events.writer.print(fmt ++ "\n", args) catch @panic("OOM");
}

fn logger(message: []const u8) void {
    note("log|{s}", .{message});
}

const addresses = [_]std.Io.net.IpAddress{
    .{ .ip4 = .{ .bytes = .{ 10, 1, 2, 3 }, .port = 5555 } },
    .{ .ip6 = .{ .bytes = .{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1 }, .port = 5555 } },
    .{ .ip6 = .{ .bytes = .{ 0xfe, 0x80, 0, 0, 0, 0, 0, 0, 0, 1, 0x0a, 0xbc, 0xff, 0xff, 0, 0 }, .port = 5555 } },
};

// A handler over a connection with no socket, whose queue is what was sent.
const Connection = struct {
    server: mc.MinecraftServer,
    reader: std.Io.Reader = .fixed(""),
    out: [1024]u8 = undefined,
    writer: std.Io.Writer = undefined,
    handler: Handler = undefined,

    fn open(c: *Connection, online: bool, address: usize) !void {
        c.* = .{ .server = .{ .online_mode = online } };
        c.writer = .fixed(&c.out);
        c.handler = .{ .gpa = gpa, .mc_server = &c.server };
        c.handler.net_manager = try mc.NetworkManager.initStreams(gpa, std.testing.io, &c.reader, &c.writer, c.handler.netHandler());
        c.handler.net_manager.remote_socket_address = addresses[address];
    }

    fn close(c: *Connection) void {
        c.handler.net_manager.deinit();
        if (c.handler.username) |name| gpa.free(name);
    }

    fn sent(c: *Connection) !void {
        for (c.handler.net_manager.data_packets.items) |packet| {
            var bytes: std.Io.Writer.Allocating = .init(gpa);
            defer bytes.deinit();
            try mc.Packet.writePacket(packet, &bytes.writer);
            note("send|{x}", .{bytes.written()});
        }
        if (c.handler.net_manager.isServerTerminating()) note("shutdown", .{});
    }

    fn check(c: *Connection, r: *const fixture.Record) !void {
        note("finished|{}", .{c.handler.finished_processing});
        var buf: [4096]i8 = undefined;
        try std.testing.expectEqualStrings(@ptrCast(fixture.parseArray(i8, r.rets[0], &buf)), events.written());
        events.clearRetainingCapacity();
    }
};

fn text(tok: []const u8, buf: []u8) []const u8 {
    return @ptrCast(fixture.parseArray(i8, tok, @ptrCast(buf)));
}

// What the server hands the login handler, so that the compiler sees it all.
test "the parts of a login that need a running server compile" {
    _ = &Handler.init;
    _ = &Handler.doLogin;
    _ = &Handler.tryLogin;
    _ = &Handler.deinit;
    _ = &Handler.setLoginPacket;
    _ = &Handler.getServerId;
    _ = &mc.MinecraftServer.startServer;
    _ = &mc.MinecraftServer.deinit;
    _ = &mc.NetworkListenThread.handleNetworkListenThread;
    _ = &mc.WorldServerMulti.init;
}

test "NetLoginHandler greets, refuses and times out as b1.7.3 does" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    events = .init(gpa);
    defer events.deinit();

    const saved_logger = Handler.logger;
    defer Handler.logger = saved_logger;
    Handler.logger = logger;
    const saved_rand = Handler.rand;
    defer Handler.rand = saved_rand;

    var c: Connection = undefined;
    var it = fixture.iter(@embedFile("fixtures/NetLoginHandler.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        var buf: [256]u8 = undefined;
        if (r.is("seed")) {
            Handler.rand = java.Random.init(r.arg(i64, 0));
        } else if (r.is("handshake")) {
            try c.open(r.arg(bool, 0), 0);
            defer c.close();
            const packet = try mc.Packet2Handshake.initUsername(gpa, "x");
            defer packet.base.release();
            c.handler.netHandler().handleHandshake(packet);
            try c.sent();
            try c.check(r);
        } else if (r.is("login")) {
            try c.open(false, 0);
            defer c.close();
            const packet = try mc.Packet1Login.initClient(gpa, text(r.args[1], &buf), r.arg(i32, 0));
            defer packet.base.release();
            c.handler.netHandler().handleLogin(packet);
            try c.sent();
            try c.check(r);
        } else if (r.is("register") or r.is("error") or r.is("address")) {
            try c.open(false, @intCast(r.arg(i32, 0)));
            defer c.close();
            if (r.arg(i32, 1) != 0) c.handler.username = try gpa.dupe(u8, "Steve");
            if (r.is("register")) {
                const packet = try mc.Packet2Handshake.initUsername(gpa, "x");
                defer packet.base.release();
                c.handler.netHandler().registerPacket(&packet.base);
            } else if (r.is("error")) {
                c.handler.netHandler().handleErrorMessage("disconnect.timeout", &.{});
            } else {
                var name: [128]u8 = undefined;
                note("{s}", .{c.handler.getUserAndIPString(&name)});
            }
            try c.sent();
            try c.check(r);
        } else if (r.is("tick")) {
            try c.open(false, 0);
            defer c.close();
            c.handler.login_timer = r.arg(i32, 0);
            for (0..2) |_| {
                const reads = c.handler.net_manager.time_since_last_read;
                const terminating = c.handler.net_manager.isServerTerminating();
                const queued = c.handler.net_manager.data_packets.items.len;
                try c.handler.tryLogin();
                if (c.handler.net_manager.time_since_last_read != reads) note("process", .{});
                // Only the first kick of a tick is new.
                if (c.handler.net_manager.data_packets.items.len != queued and !terminating) try c.sent();
            }
            try c.check(r);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
