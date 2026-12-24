const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const Manager = mc.ServerConfigurationManager;
const EntityPlayerMP = mc.ItemInWorldManager.EntityPlayerMP;
const Packet = mc.Packet3Chat.Base;
const WorldServer = mc.ChunkProviderServer.WorldServer;
const oop = java.oop;

const gpa = std.testing.allocator;

const files = [_][]const u8{ "banned-players.txt", "banned-ips.txt", "ops.txt", "white-list.txt" };

var events: std.Io.Writer.Allocating = undefined;

fn note(comptime fmt: []const u8, args: anytype) void {
    events.writer.print(fmt ++ "\n", args) catch @panic("OOM");
}

const fake = struct {
    fn send(p: *anyopaque, packet: *Packet) anyerror!void {
        const who: *EntityPlayerMP = @ptrCast(@alignCast(p));
        var bytes: std.Io.Writer.Allocating = .init(gpa);
        defer bytes.deinit();
        try Packet.writePacket(packet, &bytes.writer);
        note("send|{s}|{x}", .{ who.base.username, bytes.written() });
    }
    fn kick(p: *anyopaque, reason: []const u8) anyerror!void {
        const who: *EntityPlayerMP = @ptrCast(@alignCast(p));
        note("kick|{s}|{s}", .{ who.base.username, reason });
    }
    fn kickUser(_: *anyopaque, reason: []const u8) anyerror!void {
        note("kickUser|{s}", .{reason});
    }
    fn newPlayer(_: *anyopaque, _: *WorldServer, name: []const u8, _: mc.ItemInWorldManager) anyerror!*EntityPlayerMP {
        note("new|{s}", .{name});
        return error.NotBuilt;
    }
    fn shutdown(_: *anyopaque) void {}
    fn silent(_: []const u8) void {}
};

fn initPlayer(player: *EntityPlayerMP, id: i32, name: []const u8, dimension: i32, x: f64, y: f64, z: f64) void {
    player.* = .{ .player_net_server_handler = .{ .ptr = player, .sendPacketFn = fake.send, .kickPlayerFn = fake.kick } };
    player.base.username = name;
    player.base.dimension = dimension;
    const entity = oop.cast(mc.Entity, &player.base);
    entity.entity_id = id;
    entity.pos_x = x;
    entity.pos_y = y;
    entity.pos_z = z;
}

const Setup = struct {
    tmp: std.testing.TmpDir,
    path: [64]u8 = undefined,
    path_len: usize = 0,
    dummy: u8 = 0,
    properties: mc.PropertyManager = undefined,
    server: Manager.MinecraftServer = undefined,
    manager: ?*Manager = null,

    fn dir(self: *Setup) []const u8 {
        return self.path[0..self.path_len];
    }

    fn init(self: *Setup) !void {
        self.* = .{ .tmp = std.testing.tmpDir(.{}) };
        self.path_len = (try std.fmt.bufPrint(&self.path, ".zig-cache/tmp/{s}", .{self.tmp.sub_path})).len;
    }

    fn deinit(self: *Setup) void {
        self.close();
        self.tmp.cleanup();
    }

    fn close(self: *Setup) void {
        if (self.manager) |m| {
            m.deinit();
            self.properties.deinit();
            self.manager = null;
        }
    }

    fn clear(self: *Setup) void {
        for (files) |name| self.tmp.dir.deleteFile(std.testing.io, name) catch {};
    }

    fn write(self: *Setup, name: []const u8, data: []const u8) !void {
        try self.tmp.dir.writeFile(std.testing.io, .{ .sub_path = name, .data = data });
    }

    fn open(self: *Setup, whitelist: bool, max: i32) !*Manager {
        self.close();
        self.tmp.dir.deleteFile(std.testing.io, "server.properties") catch {};
        var buf: [128]u8 = undefined;
        const path = try std.fmt.bufPrint(&buf, "{s}/server.properties", .{self.dir()});
        self.properties = try .init(gpa, std.testing.io, path);
        try self.properties.setProperty("white-list", whitelist);
        _ = try self.properties.getIntProperty("max-players", max);
        _ = try self.properties.getIntProperty("view-distance", 7);
        self.server = .{
            .property_manager_obj = &self.properties,
            .directory = self.dir(),
            .ptr = &self.dummy,
            .initiateShutdownFn = fake.shutdown,
            .newPlayerFn = fake.newPlayer,
        };
        self.manager = try Manager.init(gpa, &self.server);
        return self.manager.?;
    }

    fn noteFiles(self: *Setup) !void {
        for (files) |name| {
            const data = self.tmp.dir.readFileAlloc(std.testing.io, name, gpa, .unlimited) catch {
                note("{s}|-", .{name});
                continue;
            };
            defer gpa.free(data);
            std.mem.replaceScalar(u8, data, '\n', '/');
            note("{s}|{s}", .{ name, data });
        }
    }
};

const Weather = struct {
    now: i64,
    rain: bool,

    fn time(p: *anyopaque) i64 {
        return @as(*Weather, @ptrCast(@alignCast(p))).now;
    }

    fn raining(p: *anyopaque) bool {
        return @as(*Weather, @ptrCast(@alignCast(p))).rain;
    }
};

const Stage = enum { lists, players, logins };

fn noteWhite(manager: *Manager) !void {
    const names = try manager.getWhiteListedIPs(gpa);
    defer gpa.free(names);
    for (names) |name| note("white|{s}", .{name});
}

fn text(tok: []const u8, buf: []u8) []const u8 {
    return @ptrCast(fixture.parseArray(i8, tok, @ptrCast(buf)));
}

fn expectEvents(r: *const fixture.Record) !void {
    var expected: [4096]u8 = undefined;
    try std.testing.expectEqualStrings(text(r.rets[0], &expected), events.written());
    events.clearRetainingCapacity();
}

test "the lists, the refused logins and the packets are those of b1.7.3" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    events = .init(gpa);
    defer events.deinit();
    const saved_logger = Manager.logger;
    defer Manager.logger = saved_logger;
    Manager.logger = fake.silent;

    var setup: Setup = undefined;
    try setup.init();
    defer setup.deinit();

    var players: [4]EntityPlayerMP = undefined;
    var stage: Stage = .lists;
    var info: mc.WorldInfo = try .initSeed(gpa, 0, "w");
    defer info.deinit();
    var login_base: mc.World = .{ .rand = .init(0) };
    var login_world: WorldServer = .{ .base = &login_base };
    const login_worlds = [2]*WorldServer{ &login_world, &login_world };

    var it = fixture.iter(@embedFile("fixtures/ServerConfigurationManager.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        var a: [256]u8 = undefined;
        var b: [256]u8 = undefined;
        if (r.is("construct")) {
            setup.close();
            setup.clear();
            for (files, 0..) |name, i| {
                const data = text(r.args[i], &a);
                if (!std.mem.eql(u8, data, "-")) try setup.write(name, data);
            }
            // The first set is the only one with a white list.
            const first = std.mem.startsWith(u8, text(r.args[0], &a), "Zed");
            const manager = try setup.open(first, 20);
            note("distance|{d}", .{manager.getMaxTrackingDistance()});
            try setup.noteFiles();
            try expectEvents(r);
        } else if (r.is("op")) {
            const manager = setup.manager.?;
            const op = text(r.args[0], &a);
            const name = text(r.args[1], &b);
            inline for (.{ "banPlayer", "pardonPlayer", "banIP", "pardonIP", "opPlayer", "deopPlayer", "addToWhiteList", "removeFromWhiteList" }) |method| {
                if (std.mem.eql(u8, op, method)) try @field(Manager, method)(manager, name);
            }
            try setup.noteFiles();
            try noteWhite(manager);
            try expectEvents(r);
        } else if (r.is("query")) {
            const name = text(r.args[0], &a);
            note("{}|{}", .{ try setup.manager.?.isAllowedToLogin(name), try setup.manager.?.isOp(name) });
            try expectEvents(r);
        } else if (r.is("reload")) {
            try setup.write(files[3], text(r.args[0], &a));
            try setup.manager.?.reloadWhiteList();
            try noteWhite(setup.manager.?);
            try expectEvents(r);
        } else if (r.is("login")) {
            const whitelist = r.arg(bool, 0);
            const max = r.arg(i32, 1);
            if (stage != .logins or setup.manager.?.white_list_enforced != whitelist or setup.manager.?.max_players != max) {
                stage = .logins;
                setup.close();
                setup.clear();
                try setup.write(files[0], "griefer\n");
                try setup.write(files[1], "6.6.6.6\n0\n");
                try setup.write(files[3], "alice\nbob\ngriefer\n");
                const manager = try setup.open(whitelist, max);
                initPlayer(&players[0], 1, "Alice", 0, 0, 0, 0);
                initPlayer(&players[1], 2, "Bob", 0, 0, 0, 0);
                try manager.player_entities.appendSlice(gpa, &.{ &players[0], &players[1] });
                setup.server.world_mngr = &login_worlds;
            }
            events.clearRetainingCapacity();
            const handler: Manager.NetLoginHandler = .{ .ptr = &setup.dummy, .remote_address = text(r.args[3], &b), .kickUserFn = fake.kickUser };
            if (setup.manager.?.login(handler, text(r.args[2], &a))) |found| {
                try std.testing.expect(found == null);
            } else |e| switch (e) {
                error.NotBuilt => {},
                error.StringIndexOutOfBounds => note("throws", .{}),
                else => return e,
            }
            try expectEvents(r);
        } else {
            if (stage != .players) {
                stage = .players;
                setup.close();
                setup.clear();
                try setup.write(files[2], "alice\ncarol\n");
                const manager = try setup.open(false, 20);
                initPlayer(&players[0], 1, "Alice", 0, 0, 64, 0);
                initPlayer(&players[1], 2, "Bob", 0, 3, 68, 0);
                initPlayer(&players[2], 3, "Carol", -1, 0, 64, 0);
                initPlayer(&players[3], 4, "dave", 0, -100, 64, 7.5);
                for (&players) |*p| try manager.player_entities.append(gpa, p);
                events.clearRetainingCapacity();
            }
            const manager = setup.manager.?;
            if (r.is("list")) {
                const list = try manager.getPlayerList(gpa);
                defer gpa.free(list);
                note("{s}", .{list});
                try expectEvents(r);
            } else if (r.is("named")) {
                const name = text(r.args[0], &a);
                note("{s}", .{if (manager.getPlayerEntity(name)) |p| p.base.username else "null"});
                try manager.sendChatMessageToPlayer(name, try std.fmt.bufPrint(&b, "hi {s}", .{name}));
                const packet = try mc.Packet3Chat.initMessage(gpa, try std.fmt.bufPrint(&b, "to {s}", .{name}));
                defer packet.base.release();
                note("{}", .{try manager.sendPacketToPlayer(name, &packet.base)});
                try expectEvents(r);
            } else if (r.is("all")) {
                const packet = try mc.Packet4UpdateTime.initTime(gpa, 5);
                defer packet.base.release();
                try manager.sendPacketToAllPlayers(&packet.base);
                try expectEvents(r);
            } else if (r.is("dimension")) {
                const dimension = try std.fmt.parseInt(i32, text(r.args[0], &a), 10);
                const packet = try mc.Packet70Bed.initReason(gpa, dimension & 1);
                defer packet.base.release();
                try manager.sendPacketToAllPlayersInDimension(&packet.base, dimension);
                try expectEvents(r);
            } else if (r.is("toOps")) {
                try manager.sendChatMessageToAllOps("ops only");
                try expectEvents(r);
            } else if (r.is("around")) {
                const packet = try mc.Packet3Chat.initMessage(gpa, "near");
                defer packet.base.release();
                const x = r.arg(f64, 0);
                const y = r.arg(f64, 1);
                const z = r.arg(f64, 2);
                const radius = r.arg(f64, 3);
                const dimension = r.arg(i32, 4);
                const except = r.arg(i32, 5);
                if (except < 0) {
                    try manager.sendPacketToPlayersAroundPoint(x, y, z, radius, dimension, &packet.base);
                } else {
                    try manager.func_28171_a(&players[@intCast(except)].base, x, y, z, radius, dimension, &packet.base);
                }
                try expectEvents(r);
            } else if (r.is("time")) {
                var vtable: mc.World.Hooks.VTable = undefined;
                vtable.getWorldTime = Weather.time;
                vtable.isRaining = Weather.raining;
                var weather: Weather = .{ .now = r.arg(i64, 0), .rain = r.arg(bool, 1) };
                var base: mc.World = .{ .rand = .init(0), .world_info = &info, .hooks = .{ .ptr = &weather, .vtable = &vtable } };
                var world: WorldServer = .{ .base = &base };
                try manager.func_28170_a(&players[1], &world);
                try expectEvents(r);
            } else try cov.skip(gpa, &rec);
        }
    }
    try cov.finish();
}

// Zig only checks what is referenced; no fixture reaches these yet.
test "the methods that need a running server compile" {
    _ = &Manager.setPlayerManager;
    _ = &Manager.func_28172_a;
    _ = &Manager.readPlayerDataFromFile;
    _ = &Manager.playerLoggedIn;
    _ = &Manager.func_613_b;
    _ = &Manager.playerLoggedOut;
    _ = &Manager.recreatePlayerEntity;
    _ = &Manager.sendPlayerToOtherDimension;
    _ = &Manager.onTick;
    _ = &Manager.markBlockNeedsUpdate;
    _ = &Manager.savePlayerStates;
    _ = &Manager.sentTileEntityToPlayer;
    _ = &Manager.func_30008_g;
}
