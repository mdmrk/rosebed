const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const Handler = mc.ConsoleCommandHandler;
const Manager = Handler.ServerConfigurationManager;
const Item = mc.Item;
const EntityPlayerMP = mc.ItemInWorldManager.EntityPlayerMP;
const WorldServer = mc.ChunkProviderServer.WorldServer;

const gpa = std.testing.allocator;

var events: std.Io.Writer.Allocating = undefined;
var players: [7]EntityPlayerMP = undefined;
var sender: []const u8 = "";

fn note(comptime fmt: []const u8, args: anytype) void {
    events.writer.print(fmt ++ "\n", args) catch @panic("OOM");
}

fn find(name: []const u8) ?*EntityPlayerMP {
    for (&players) |*p| if (std.ascii.eqlIgnoreCase(p.base.username, name)) return p;
    return null;
}

const fake = struct {
    fn getPlayerList(_: *anyopaque, _: std.mem.Allocator) anyerror![]const u8 {
        return "Alice, Bob";
    }
    fn savePlayerStates(_: *anyopaque) anyerror!void {
        note("savePlayerStates", .{});
    }
    fn named(comptime tag: []const u8) *const fn (*anyopaque, []const u8) anyerror!void {
        return struct {
            fn call(_: *anyopaque, a: []const u8) anyerror!void {
                note(tag ++ "|{s}", .{a});
            }
        }.call;
    }
    fn chatTo(_: *anyopaque, a: []const u8, b: []const u8) anyerror!void {
        note("chatTo|{s}|{s}", .{ a, b });
    }
    fn getPlayerEntity(_: *anyopaque, a: []const u8) ?*EntityPlayerMP {
        return find(a);
    }
    fn message(packet: *mc.Packet3Chat.Base) []const u8 {
        return java.oop.cast(mc.Packet3Chat, packet).message.?;
    }
    fn toAll(_: *anyopaque, packet: *mc.Packet3Chat.Base) anyerror!void {
        note("toAll|{s}", .{message(packet)});
    }
    fn toPlayer(_: *anyopaque, a: []const u8, packet: *mc.Packet3Chat.Base) anyerror!bool {
        note("toPlayer|{s}|{s}", .{ a, message(packet) });
        return find(a) != null;
    }
    fn getWhiteListedIPs(_: *anyopaque) []const []const u8 {
        return &.{ "zed", "amy" };
    }
    fn reloadWhiteList(_: *anyopaque) anyerror!void {
        note("reloadWhiteList", .{});
    }

    const vtable: Manager.Hooks.VTable = .{
        .getPlayerList = getPlayerList,
        .savePlayerStates = savePlayerStates,
        .opPlayer = named("opPlayer"),
        .deopPlayer = named("deopPlayer"),
        .sendChatMessageToPlayer = chatTo,
        .banIP = named("banIP"),
        .pardonIP = named("pardonIP"),
        .banPlayer = named("banPlayer"),
        .pardonPlayer = named("pardonPlayer"),
        .getPlayerEntity = getPlayerEntity,
        .sendPacketToAllPlayers = toAll,
        .sendPacketToPlayer = toPlayer,
        .sendChatMessageToAllOps = named("toOps"),
        .addToWhiteList = named("addToWhiteList"),
        .removeFromWhiteList = named("removeFromWhiteList"),
        .getWhiteListedIPs = getWhiteListedIPs,
        .reloadWhiteList = reloadWhiteList,
    };

    fn kick(p: *anyopaque, reason: []const u8) anyerror!void {
        const who: *EntityPlayerMP = @ptrCast(@alignCast(p));
        note("kick|{s}|{s}", .{ who.base.username, reason });
    }
    fn teleport(p: *anyopaque, x: f64, y: f64, z: f64, yaw: f32, pitch: f32) anyerror!void {
        const who: *EntityPlayerMP = @ptrCast(@alignCast(p));
        note("teleport|{s}|{d}|{d}|{d}|{d}|{d}", .{ who.base.username, @as(i64, @bitCast(x)), @as(i64, @bitCast(y)), @as(i64, @bitCast(z)), @as(i32, @bitCast(yaw)), @as(i32, @bitCast(pitch)) });
    }
    fn send(_: *anyopaque, _: *mc.Packet3Chat.Base) anyerror!void {
        unreachable;
    }
    fn drop(who: *mc.EntityPlayer, stack: *mc.ItemStack, _: bool) void {
        note("drop|{s}|{d}|{d}|{d}", .{ who.username, stack.item_id, stack.stack_size, stack.getItemDamage() });
    }
    fn canSave(_: *anyopaque) bool {
        note("saveWorld", .{});
        return false;
    }
    fn shutdown(_: *anyopaque) void {
        note("shutdown", .{});
    }
    fn logger(line: []const u8) void {
        note("logger|{s}", .{line});
    }
};

const Listener = struct {
    pub fn log(_: *Listener, line: []const u8) void {
        note("log|{s}", .{line});
    }
    pub fn getUsername(_: *Listener) []const u8 {
        return sender;
    }
};

fn addPlayer(i: usize, name: []const u8, dimension: i32, x: f64, yaw: f32) void {
    players[i] = .{ .player_net_server_handler = .{ .ptr = &players[i], .sendPacketFn = fake.send, .kickPlayerFn = fake.kick, .teleportToFn = fake.teleport } };
    const p = &players[i].base;
    p.username = name;
    p.dimension = dimension;
    p.drop_hook = fake.drop;
    const e = java.oop.cast(mc.Entity, p);
    e.pos_x = x;
    e.pos_y = x + 64.5;
    e.pos_z = -x;
    e.rotation_yaw = yaw;
    e.rotation_pitch = -yaw / 4.0;
}

fn text(tok: []const u8, buf: []u8) []const u8 {
    return @ptrCast(fixture.parseArray(i8, tok, @ptrCast(buf)));
}

test "console commands do what those of b1.7.3 do" {
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    events = .init(gpa);
    defer events.deinit();

    addPlayer(0, "Alice", 0, 12.25, 90.0);
    addPlayer(1, "Bob", 0, -3000.5, -45.5);
    addPlayer(2, "Carol", -1, 1.0, 0.0);
    addPlayer(3, "Dave", 0, -0.0, -0.0);
    addPlayer(4, "DAVE", 1, 5.0, 1.0);
    addPlayer(5, "\u{c9}lodie", 0, 7.0, 2.0);
    addPlayer(6, "b\u{d6}b", 0, 8.0, 3.0);

    var dummy_manager: u8 = 0;
    var manager: Manager = .{ .gpa = gpa, .mc_server = undefined, .hooks = .{ .ptr = &dummy_manager, .vtable = &fake.vtable } };
    defer manager.player_entities.deinit(gpa);
    for (&players) |*p| try manager.player_entities.append(gpa, p);

    var chunk_vtable: mc.IChunkProvider.VTable = undefined;
    chunk_vtable.canSave = fake.canSave;
    var infos: [2]mc.WorldInfo = undefined;
    var bases: [2]mc.World = undefined;
    var servers: [2]WorldServer = undefined;
    var worlds: [2]*WorldServer = undefined;
    for (&infos, &bases, &servers, &worlds) |*info, *base, *server, *world| {
        info.* = try .initSeed(gpa, 0, "w");
        base.* = .{ .rand = .init(0), .random_seed = 0, .world_info = info, .chunk_provider = .{ .ptr = &dummy_manager, .vtable = &chunk_vtable } };
        server.* = .{ .base = base };
        world.* = server;
    }
    defer for (&infos) |*info| info.deinit();
    bases[1].func_32005_b(123);

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var path_buf: [256]u8 = undefined;
    const path = try std.fmt.bufPrint(&path_buf, ".zig-cache/tmp/{s}/server.properties", .{tmp.sub_path});
    var properties: mc.PropertyManager = try .init(gpa, std.testing.io, path);
    defer properties.deinit();
    try properties.setProperty("white-list", false);

    var server: Handler.MinecraftServer = .{
        .config_manager = &manager,
        .world_mngr = &worlds,
        .property_manager_obj = &properties,
        .hooks = .{ .ptr = &dummy_manager, .vtable = &.{ .initiateShutdown = fake.shutdown } },
    };
    manager.mc_server = &server;
    const saved_logger = Handler.minecraft_logger;
    defer Handler.minecraft_logger = saved_logger;
    Handler.minecraft_logger = fake.logger;

    const saved_items = Item.itemsList;
    defer Item.itemsList = saved_items;
    Item.itemsList = @splat(null);
    var registered_item: Item = undefined;

    var handler: Handler = .init(gpa, &server);
    var listener: Listener = .{};

    var it = fixture.iter(@embedFile("fixtures/ConsoleCommandHandler.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("items")) {
            var ids: [4096]i32 = undefined;
            for (fixture.parseArray(i32, r.rets[0], &ids)) |id| Item.itemsList[@intCast(id)] = &registered_item;
        } else if (r.is("handleCommand")) {
            var sender_buf: [16]u8 = undefined;
            var command_buf: [256]u8 = undefined;
            var expected: [4096]u8 = undefined;
            sender = text(r.args[0], &sender_buf);
            events.clearRetainingCapacity();
            const command: mc.ServerCommand = .init(text(r.args[1], &command_buf), .from(Listener, &listener));
            handler.handleCommand(command) catch |e| switch (e) {
                error.StringIndexOutOfBounds => note("throws|StringIndexOutOfBoundsException", .{}),
                error.ArrayIndexOutOfBounds => note("throws|ArrayIndexOutOfBoundsException", .{}),
                else => return e,
            };
            for (worlds) |w| note("world|{}|{d}", .{ w.level_saving, w.base.getWorldTime() });
            note("whitelist|{s}", .{try properties.getStringProperty("white-list", "?")});
            try std.testing.expectEqualStrings(text(r.rets[0], &expected), events.written());
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
