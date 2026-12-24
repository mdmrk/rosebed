const std = @import("std");

const mc = @import("mc");

const fixture = @import("fixture.zig");

const Server = mc.MinecraftServer;
const Manager = mc.ServerConfigurationManager;
const Handler = mc.ConsoleCommandHandler;
const WorldServer = mc.ChunkProviderServer.WorldServer;
const gpa = std.testing.allocator;

var events: std.Io.Writer.Allocating = undefined;

fn note(comptime fmt: []const u8, args: anytype) void {
    events.writer.print(fmt ++ "\n", args) catch @panic("OOM");
}

fn levelName(level: Server.Level) []const u8 {
    return switch (level) {
        .info => "INFO",
        .warning => "WARNING",
        .severe => "SEVERE",
    };
}

fn serverLogger(level: Server.Level, message: []const u8) void {
    note("logger|{s}|{s}", .{ levelName(level), message });
}

// The Java logger is one object for both classes.
fn handlerLogger(message: []const u8) void {
    note("logger|INFO|{s}", .{message});
}

const Fake = struct {
    id: i32,

    fn canSave(p: *anyopaque) bool {
        const self: *Fake = @ptrCast(@alignCast(p));
        note("saveWorld|{d}|true|true", .{self.id});
        return false;
    }
    fn flush(p: *anyopaque, world: *WorldServer) void {
        const worlds: *[2]WorldServer = @ptrCast(@alignCast(p));
        note("flush|{d}", .{@intFromBool(world == &worlds[1])});
    }
    fn savePlayerStates(_: *anyopaque) anyerror!void {
        note("savePlayerStates", .{});
    }
};

const Listener = struct {
    server: *Server,
    again: ?[]const u8 = null,
    username: []const u8,

    pub fn log(self: *Listener, message: []const u8) void {
        note("log|{s}", .{message});
        if (self.again) |command| {
            self.again = null;
            self.server.addCommand(command, .from(Listener, self)) catch @panic("OOM");
        }
    }
    pub fn getUsername(self: *Listener) []const u8 {
        return self.username;
    }
};

const Box = struct {
    id: i32,
    listener: *Listener,

    pub fn update(self: *Box) void {
        note("update|{d}", .{self.id});
        if (self.id == 1) self.listener.server.addCommand("unknown from box", .from(Listener, self.listener)) catch @panic("OOM");
    }
};

fn text(tok: []const u8, buf: []u8) []const u8 {
    return @ptrCast(fixture.parseArray(i8, tok, @ptrCast(buf)));
}

fn check(r: *const fixture.Record) !void {
    var buf: [65536]u8 = undefined;
    try std.testing.expectEqualStrings(text(r.rets[0], &buf), events.written());
    events.clearRetainingCapacity();
}

test "the server's console queue, accessors, saving and tick behave as b1.7.3's" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    events = .init(gpa);
    defer events.deinit();

    const saved_logger = Server.logger;
    defer Server.logger = saved_logger;
    Server.logger = serverLogger;
    const saved_handler_logger = Handler.minecraft_logger;
    defer Handler.minecraft_logger = saved_handler_logger;
    Handler.minecraft_logger = handlerLogger;

    var server: Server = .init(gpa, std.testing.io);
    defer {
        // The trackers, the manager and the network thread are the test's to free.
        server.entity_tracker = .{ null, null };
        server.config_manager = null;
        server.network_server = null;
        server.deinit();
    }

    var fakes = [_]Fake{ .{ .id = 0 }, .{ .id = 1 } };
    var vtables: [2]mc.IChunkProvider.VTable = undefined;
    var bases: [2]mc.World = undefined;
    var worlds_storage: [2]WorldServer = undefined;
    var worlds: [2]*WorldServer = undefined;
    for (&fakes, &vtables, &bases, &worlds_storage, &worlds) |*f, *vtable, *base, *world_server, *world| {
        vtable.canSave = Fake.canSave;
        base.* = .{ .rand = .init(0), .chunk_provider = .{ .ptr = f, .vtable = vtable } };
        world_server.* = .{ .base = base };
        world.* = world_server;
    }

    var manager_vtable: Manager.Hooks.VTable = undefined;
    manager_vtable.savePlayerStates = Fake.savePlayerStates;
    var dummy: u8 = 0;
    var manager: Manager = .{ .gpa = gpa, .mc_server = &server, .hooks = .{ .ptr = &dummy, .vtable = &manager_vtable } };

    var listener: Listener = .{ .server = &server, .again = "?", .username = "Rcon" };
    var box_listener: Listener = .{ .server = &server, .username = "box" };
    var boxes = [_]Box{ .{ .id = 0, .listener = &box_listener }, .{ .id = 1, .listener = &box_listener }, .{ .id = 2, .listener = &box_listener } };

    var network: mc.NetworkListenThread = .{ .gpa = gpa, .io = std.testing.io, .server_socket = undefined, .mc_server = &server };
    var trackers: [2]?*mc.EntityTracker = .{ null, null };
    defer for (trackers) |tracker| if (tracker) |t| t.deinit();
    var players: [2]?*mc.PlayerManager = .{ null, null };
    defer for (players) |player| if (player) |p| p.deinit();
    defer Server.field_6037_b.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/MinecraftServer.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("seed")) {
            var buf: [128]u8 = undefined;
            try r.expect(i64, 0, Server.parseSeed(text(r.args[0], &buf)));
        } else if (r.is("init")) {
            try r.expect(bool, 0, Server.isServerRunning(&server));
            try r.expect(bool, 1, server.server_stopped);
            try r.expect(bool, 2, server.current_task == null);
            try r.expect(i32, 3, server.percent_done);
        } else if (r.is("accessors")) {
            note("username|{s}", .{server.getUsername()});
            const path = try server.getFile(gpa, "ops.txt");
            defer gpa.free(path);
            note("file|{s}", .{path});
            server.log("plain");
            server.logWarning("careful");
            server.outputPercentRemaining("Preparing spawn area", 42);
            note("task|{s}|{d}", .{ server.current_task orelse "null", server.percent_done });
            server.clearCurrentTask();
            note("task|{s}|{d}", .{ server.current_task orelse "null", server.percent_done });

            server.world_mngr = &worlds;
            for (&players, 0..) |*player, i| {
                player.* = try mc.PlayerManager.init(gpa, &server, if (i == 0) 0 else -1, 10);
                manager.player_manager_obj[i] = player.*;
            }
            server.config_manager = &manager;
            for (&trackers, 0..) |*tracker, i| {
                tracker.* = try mc.EntityTracker.init(gpa, &server, if (i == 0) 0 else -1);
                server.entity_tracker[i] = tracker.*;
            }
            server.config_manager = null;
            var d: i32 = -3;
            while (d <= 3) : (d += 1) {
                note("dimension|{d}|{d}|{d}", .{ d, @intFromBool(server.getWorldManager(d) == worlds[1]), @intFromBool(server.getEntityTracker(d) == trackers[1].?) });
            }
            server.initiateShutdown();
            note("running|{}", .{Server.isServerRunning(&server)});
            try check(r);
        } else if (r.is("save")) {
            server.hooks = .{ .ptr = &worlds_storage, .vtable = &.{ .func_30006_w = Fake.flush } };
            try server.saveServerWorld();
            try check(r);
        } else if (r.is("stop")) {
            const variant = r.arg(i32, 0);
            if (variant == 1) server.config_manager = &manager;
            if (variant == 2) server.world_mngr = &.{};
            server.stopServer() catch |e| switch (e) {
                error.NullPointer => note("throws|NullPointerException", .{}),
                else => return e,
            };
            try check(r);
        } else if (r.is("commands")) {
            server.command_handler = .init(gpa, &server);
            try server.commandLineParser();
            for ([_][]const u8{ "help", "first unknown", "HELP second" }) |command| {
                try server.addCommand(command, .from(Listener, &listener));
            }
            note("queued", .{});
            try server.commandLineParser();
            note("drained", .{});
            try server.commandLineParser();
            try check(r);
        } else if (r.is("tick")) {
            if (r.arg(i32, 0) == 0) {
                server.world_mngr = &.{};
                server.network_server = &network;
                for (&boxes) |*box| try server.func_6022_a(.from(Box, box));
                const names = [_][]const u8{ "a", "b", "c", "d", "Aa", "BB" };
                const ticks = [_]i32{ 0, 1, 3, -5, 2, std.math.maxInt(i32) };
                for (names, ticks) |name, left| _ = try Server.field_6037_b.put(gpa, name, left);
            }
            try server.addCommand("?", .from(Listener, &listener));
            try server.doTick();
            // TreeMap order.
            for ([_][]const u8{ "Aa", "BB", "a", "b", "c", "d" }) |name| {
                if (Server.field_6037_b.get(name)) |left| note("timer|{s}|{d}", .{ name, left });
            }
            try check(r);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
