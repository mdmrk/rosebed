const std = @import("std");

const java = @import("java");

const Entity = @import("../entity/Entity.zig");
const Item = @import("../item/Item.zig");
const ItemStack = @import("../item/ItemStack.zig");
const Packet = @import("../net/Packet.zig");
const Packet3Chat = @import("../net/Packet3Chat.zig");
const ICommandListener = @import("../util/ICommandListener.zig");
const PropertyManager = @import("../util/PropertyManager.zig");
const ServerCommand = @import("../util/ServerCommand.zig");
const ChunkProviderServer = @import("../world/ChunkProviderServer.zig");
const ItemInWorldManager = @import("../world/ItemInWorldManager.zig");

const Class = @This();

const EntityPlayerMP = ItemInWorldManager.EntityPlayerMP;
const WorldServer = ChunkProviderServer.WorldServer;

// TODO(port: ServerConfigurationManager)
pub const ServerConfigurationManager = struct {
    player_entities: std.ArrayList(*EntityPlayerMP) = .empty,
    ptr: *anyopaque,
    vtable: *const VTable,

    pub const VTable = struct {
        getPlayerList: *const fn (*anyopaque, std.mem.Allocator) anyerror![]const u8,
        savePlayerStates: *const fn (*anyopaque) anyerror!void,
        opPlayer: *const fn (*anyopaque, []const u8) anyerror!void,
        deopPlayer: *const fn (*anyopaque, []const u8) anyerror!void,
        sendChatMessageToPlayer: *const fn (*anyopaque, []const u8, []const u8) anyerror!void,
        banIP: *const fn (*anyopaque, []const u8) anyerror!void,
        pardonIP: *const fn (*anyopaque, []const u8) anyerror!void,
        banPlayer: *const fn (*anyopaque, []const u8) anyerror!void,
        pardonPlayer: *const fn (*anyopaque, []const u8) anyerror!void,
        getPlayerEntity: *const fn (*anyopaque, []const u8) ?*EntityPlayerMP,
        sendPacketToAllPlayers: *const fn (*anyopaque, *Packet) anyerror!void,
        sendPacketToPlayer: *const fn (*anyopaque, []const u8, *Packet) anyerror!bool,
        sendChatMessageToAllOps: *const fn (*anyopaque, []const u8) anyerror!void,
        addToWhiteList: *const fn (*anyopaque, []const u8) anyerror!void,
        removeFromWhiteList: *const fn (*anyopaque, []const u8) anyerror!void,
        // In the iteration order of the set.
        getWhiteListedIPs: *const fn (*anyopaque) []const []const u8,
        reloadWhiteList: *const fn (*anyopaque) anyerror!void,
    };
};

// TODO(port: MinecraftServer)
pub const MinecraftServer = struct {
    config_manager: ?*ServerConfigurationManager,
    world_mngr: []const *WorldServer,
    property_manager_obj: *PropertyManager,
    ptr: *anyopaque,
    initiateShutdownFn: *const fn (*anyopaque) void,
};

fn logInfo(message: []const u8) void {
    std.log.info("{s}", .{message});
}

/// java: ConsoleCommandHandler.<clinit>()V
pub var minecraft_logger: *const fn ([]const u8) void = logInfo;

gpa: std.mem.Allocator,
minecraft_server: *MinecraftServer,

/// java: ConsoleCommandHandler.<init>(LMinecraftServer;)V
pub fn init(gpa: std.mem.Allocator, minecraft_server: *MinecraftServer) Class {
    return .{ .gpa = gpa, .minecraft_server = minecraft_server };
}

/// java: ConsoleCommandHandler.handleCommand(LServerCommand;)V
pub fn handleCommand(self: *Class, command: ServerCommand) !void {
    var arena_state: std.heap.ArenaAllocator = .init(self.gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    var var2 = command.command;
    const var3 = command.command_listener;
    const var4 = var3.getUsername();
    const var5 = self.minecraft_server.config_manager;
    const lower = try toLowerCase(arena, var2);
    if (!startsWith(lower, "help") and !startsWith(lower, "?")) {
        if (startsWith(lower, "list")) {
            const list = try var5.?.vtable.getPlayerList(var5.?.ptr, arena);
            var3.log(try std.fmt.allocPrint(arena, "Connected players: {s}", .{list}));
        } else if (startsWith(lower, "stop")) {
            try self.sendNoticeToOps(var4, "Stopping the server..");
            self.minecraft_server.initiateShutdownFn(self.minecraft_server.ptr);
        } else if (startsWith(lower, "save-all")) {
            try self.sendNoticeToOps(var4, "Forcing save..");
            if (var5) |manager| try manager.vtable.savePlayerStates(manager.ptr);

            var var6: usize = 0;
            while (var6 < self.minecraft_server.world_mngr.len) : (var6 += 1) {
                const var7 = self.minecraft_server.world_mngr[var6];
                try var7.base.saveWorld(true, null);
            }

            try self.sendNoticeToOps(var4, "Save complete.");
        } else if (startsWith(lower, "save-off")) {
            try self.sendNoticeToOps(var4, "Disabling level saving..");

            for (self.minecraft_server.world_mngr) |var7| var7.level_saving = true;
        } else if (startsWith(lower, "save-on")) {
            try self.sendNoticeToOps(var4, "Enabling level saving..");

            for (self.minecraft_server.world_mngr) |var7| var7.level_saving = false;
        } else if (startsWith(lower, "op ")) {
            const var13 = try argument(var2);
            try var5.?.vtable.opPlayer(var5.?.ptr, var13);
            try self.sendNoticeToOps(var4, try std.fmt.allocPrint(arena, "Opping {s}", .{var13}));
            try var5.?.vtable.sendChatMessageToPlayer(var5.?.ptr, var13, "\u{a7}eYou are now op!");
        } else if (startsWith(lower, "deop ")) {
            const var13 = try argument(var2);
            try var5.?.vtable.deopPlayer(var5.?.ptr, var13);
            try var5.?.vtable.sendChatMessageToPlayer(var5.?.ptr, var13, "\u{a7}eYou are no longer op!");
            try self.sendNoticeToOps(var4, try std.fmt.allocPrint(arena, "De-opping {s}", .{var13}));
        } else if (startsWith(lower, "ban-ip ")) {
            const var13 = try argument(var2);
            try var5.?.vtable.banIP(var5.?.ptr, var13);
            try self.sendNoticeToOps(var4, try std.fmt.allocPrint(arena, "Banning ip {s}", .{var13}));
        } else if (startsWith(lower, "pardon-ip ")) {
            const var13 = try argument(var2);
            try var5.?.vtable.pardonIP(var5.?.ptr, var13);
            try self.sendNoticeToOps(var4, try std.fmt.allocPrint(arena, "Pardoning ip {s}", .{var13}));
        } else if (startsWith(lower, "ban ")) {
            const var13 = try argument(var2);
            try var5.?.vtable.banPlayer(var5.?.ptr, var13);
            try self.sendNoticeToOps(var4, try std.fmt.allocPrint(arena, "Banning {s}", .{var13}));
            if (var5.?.vtable.getPlayerEntity(var5.?.ptr, var13)) |var14| {
                try var14.player_net_server_handler.kickPlayer("Banned by admin");
            }
        } else if (startsWith(lower, "pardon ")) {
            const var13 = try argument(var2);
            try var5.?.vtable.pardonPlayer(var5.?.ptr, var13);
            try self.sendNoticeToOps(var4, try std.fmt.allocPrint(arena, "Pardoning {s}", .{var13}));
        } else if (startsWith(lower, "kick ")) {
            const var13 = try argument(var2);
            var var14: ?*EntityPlayerMP = null;

            var var8: usize = 0;
            while (var8 < var5.?.player_entities.items.len) : (var8 += 1) {
                const var9 = var5.?.player_entities.items[var8];
                if (equalsIgnoreCase(var9.base.username, var13)) var14 = var9;
            }

            if (var14) |player| {
                try player.player_net_server_handler.kickPlayer("Kicked by admin");
                try self.sendNoticeToOps(var4, try std.fmt.allocPrint(arena, "Kicking {s}", .{player.base.username}));
            } else {
                var3.log(try std.fmt.allocPrint(arena, "Can't find user {s}. No kick.", .{var13}));
            }
        } else if (startsWith(lower, "tp ")) {
            const var18 = try split(arena, var2);
            if (var18.len == 3) {
                const found14 = var5.?.vtable.getPlayerEntity(var5.?.ptr, var18[1]);
                const found15 = var5.?.vtable.getPlayerEntity(var5.?.ptr, var18[2]);
                if (found14 == null) {
                    var3.log(try std.fmt.allocPrint(arena, "Can't find user {s}. No tp.", .{var18[1]}));
                } else if (found15 == null) {
                    var3.log(try std.fmt.allocPrint(arena, "Can't find user {s}. No tp.", .{var18[2]}));
                } else if (found14.?.base.dimension != found15.?.base.dimension) {
                    var3.log(try std.fmt.allocPrint(arena, "User {s} and {s} are in different dimensions. No tp.", .{ var18[1], var18[2] }));
                } else {
                    const target = java.oop.cast(Entity, &found15.?.base);
                    try found14.?.player_net_server_handler.teleportTo(target.pos_x, target.pos_y, target.pos_z, target.rotation_yaw, target.rotation_pitch);
                    try self.sendNoticeToOps(var4, try std.fmt.allocPrint(arena, "Teleporting {s} to {s}.", .{ var18[1], var18[2] }));
                }
            } else {
                var3.log("Syntax error, please provice a source and a target.");
            }
        } else if (startsWith(lower, "give ")) {
            const var18 = try split(arena, var2);
            if (var18.len != 3 and var18.len != 4) return;

            const var16 = var18[1];
            if (var5.?.vtable.getPlayerEntity(var5.?.ptr, var16)) |var15| {
                if (java.int.parseInt(var18[2])) |var17| {
                    if (var17 < 0 or var17 >= Item.itemsList.len) return error.ArrayIndexOutOfBounds;
                    if (Item.itemsList[@intCast(var17)] != null) {
                        try self.sendNoticeToOps(var4, try std.fmt.allocPrint(arena, "Giving {s} some {d}", .{ var15.base.username, var17 }));
                        var var10: i32 = 1;
                        if (var18.len > 3) var10 = tryParse(var18[3], 1);

                        if (var10 < 1) var10 = 1;

                        if (var10 > 64) var10 = 64;

                        var stack: ItemStack = .init(var17, var10, 0);
                        var15.base.dropPlayerItem(&stack);
                    } else {
                        var3.log(try std.fmt.allocPrint(arena, "There's no item with id {d}", .{var17}));
                    }
                } else |_| {
                    var3.log(try std.fmt.allocPrint(arena, "There's no item with id {s}", .{var18[2]}));
                }
            } else {
                var3.log(try std.fmt.allocPrint(arena, "Can't find user {s}", .{var16}));
            }
        } else if (startsWith(lower, "time ")) {
            const var18 = try split(arena, var2);
            if (var18.len != 3) return;

            const var16 = var18[1];

            if (java.int.parseInt(var18[2])) |var8| {
                if (equalsIgnoreCase("add", var16)) {
                    for (self.minecraft_server.world_mngr) |var19| {
                        var19.base.func_32005_b(var19.base.getWorldTime() +% @as(i64, var8));
                    }

                    try self.sendNoticeToOps(var4, try std.fmt.allocPrint(arena, "Added {d} to time", .{var8}));
                } else if (equalsIgnoreCase("set", var16)) {
                    for (self.minecraft_server.world_mngr) |var19| {
                        var19.base.func_32005_b(var8);
                    }

                    try self.sendNoticeToOps(var4, try std.fmt.allocPrint(arena, "Set time to {d}", .{var8}));
                } else {
                    var3.log("Unknown method, use either \"add\" or \"set\"");
                }
            } else |_| {
                var3.log(try std.fmt.allocPrint(arena, "Unable to convert time value, {s}", .{var18[2]}));
            }
        } else if (startsWith(lower, "say ")) {
            var2 = try argument(var2);
            minecraft_logger(try std.fmt.allocPrint(arena, "[{s}] {s}", .{ var4, var2 }));
            const packet = try Packet3Chat.initMessage(self.gpa, try std.fmt.allocPrint(arena, "\u{a7}d[Server] {s}", .{var2}));
            defer packet.base.release();
            try var5.?.vtable.sendPacketToAllPlayers(var5.?.ptr, &packet.base);
        } else if (startsWith(lower, "tell ")) {
            const var18 = try split(arena, var2);
            if (var18.len >= 3) {
                var2 = try argument(var2);
                var2 = try argument(var2);
                minecraft_logger(try std.fmt.allocPrint(arena, "[{s}->{s}] {s}", .{ var4, var18[1], var2 }));
                var2 = try std.fmt.allocPrint(arena, "\u{a7}7{s} whispers {s}", .{ var4, var2 });
                minecraft_logger(var2);
                const packet = try Packet3Chat.initMessage(self.gpa, var2);
                defer packet.base.release();
                if (!try var5.?.vtable.sendPacketToPlayer(var5.?.ptr, var18[1], &packet.base)) {
                    var3.log("There's no player by that name online.");
                }
            }
        } else if (startsWith(lower, "whitelist ")) {
            try self.handleWhitelist(var4, var2, var3);
        } else {
            minecraft_logger("Unknown console command. Type \"help\" for help.");
        }
    } else {
        printHelp(var3);
    }
}

/// java: ConsoleCommandHandler.handleWhitelist(Ljava/lang/String;Ljava/lang/String;LICommandListener;)V
fn handleWhitelist(self: *Class, var1: []const u8, var2: []const u8, var3: ICommandListener) !void {
    var arena_state: std.heap.ArenaAllocator = .init(self.gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    const var4 = try split(arena, var2);
    if (var4.len >= 2) {
        const var5 = try toLowerCase(arena, var4[1]);
        if (std.mem.eql(u8, "on", var5)) {
            try self.sendNoticeToOps(var1, "Turned on white-listing");
            try self.minecraft_server.property_manager_obj.setProperty("white-list", true);
        } else if (std.mem.eql(u8, "off", var5)) {
            try self.sendNoticeToOps(var1, "Turned off white-listing");
            try self.minecraft_server.property_manager_obj.setProperty("white-list", false);
        } else if (std.mem.eql(u8, "list", var5)) {
            const manager = self.minecraft_server.config_manager.?;
            var var7: std.ArrayList(u8) = .empty;
            for (manager.vtable.getWhiteListedIPs(manager.ptr)) |var9| {
                try var7.appendSlice(arena, var9);
                try var7.append(arena, ' ');
            }

            var3.log(try std.fmt.allocPrint(arena, "White-listed players: {s}", .{var7.items}));
        } else if (std.mem.eql(u8, "add", var5) and var4.len == 3) {
            const var10 = try toLowerCase(arena, var4[2]);
            const manager = self.minecraft_server.config_manager.?;
            try manager.vtable.addToWhiteList(manager.ptr, var10);
            try self.sendNoticeToOps(var1, try std.fmt.allocPrint(arena, "Added {s} to white-list", .{var10}));
        } else if (std.mem.eql(u8, "remove", var5) and var4.len == 3) {
            const var10 = try toLowerCase(arena, var4[2]);
            const manager = self.minecraft_server.config_manager.?;
            try manager.vtable.removeFromWhiteList(manager.ptr, var10);
            try self.sendNoticeToOps(var1, try std.fmt.allocPrint(arena, "Removed {s} from white-list", .{var10}));
        } else if (std.mem.eql(u8, "reload", var5)) {
            const manager = self.minecraft_server.config_manager.?;
            try manager.vtable.reloadWhiteList(manager.ptr);
            try self.sendNoticeToOps(var1, "Reloaded white-list from file");
        }
    }
}

/// java: ConsoleCommandHandler.printHelp(LICommandListener;)V
fn printHelp(var1: ICommandListener) void {
    var1.log("To run the server without a gui, start it like this:");
    var1.log("   java -Xmx1024M -Xms1024M -jar minecraft_server.jar nogui");
    var1.log("Console commands:");
    var1.log("   help  or  ?               shows this message");
    var1.log("   kick <player>             removes a player from the server");
    var1.log("   ban <player>              bans a player from the server");
    var1.log("   pardon <player>           pardons a banned player so that they can connect again");
    var1.log("   ban-ip <ip>               bans an IP address from the server");
    var1.log("   pardon-ip <ip>            pardons a banned IP address so that they can connect again");
    var1.log("   op <player>               turns a player into an op");
    var1.log("   deop <player>             removes op status from a player");
    var1.log("   tp <player1> <player2>    moves one player to the same location as another player");
    var1.log("   give <player> <id> [num]  gives a player a resource");
    var1.log("   tell <player> <message>   sends a private message to a player");
    var1.log("   stop                      gracefully stops the server");
    var1.log("   save-all                  forces a server-wide level save");
    var1.log("   save-off                  disables terrain saving (useful for backup scripts)");
    var1.log("   save-on                   re-enables terrain saving");
    var1.log("   list                      lists all currently connected players");
    var1.log("   say <message>             broadcasts a message to all players");
    var1.log("   time <add|set> <amount>   adds to or sets the world time (0-24000)");
}

/// java: ConsoleCommandHandler.sendNoticeToOps(Ljava/lang/String;Ljava/lang/String;)V
fn sendNoticeToOps(self: *Class, var1: []const u8, var2: []const u8) !void {
    const var3 = try std.fmt.allocPrint(self.gpa, "{s}: {s}", .{ var1, var2 });
    defer self.gpa.free(var3);
    const message = try std.fmt.allocPrint(self.gpa, "\u{a7}7({s})", .{var3});
    defer self.gpa.free(message);
    const manager = self.minecraft_server.config_manager.?;
    try manager.vtable.sendChatMessageToAllOps(manager.ptr, message);
    minecraft_logger(var3);
}

/// java: ConsoleCommandHandler.tryParse(Ljava/lang/String;I)I
fn tryParse(var1: []const u8, var2: i32) i32 {
    return java.int.parseInt(var1) catch var2;
}

fn startsWith(s: []const u8, prefix: []const u8) bool {
    return std.mem.startsWith(u8, s, prefix);
}

// String.trim: every char up to the space goes.
fn trim(s: []const u8) []const u8 {
    var start: usize = 0;
    var end = s.len;
    while (start < end and s[start] <= ' ') start += 1;
    while (end > start and s[end - 1] <= ' ') end -= 1;
    return s[start..end];
}

// s.substring(s.indexOf(" ")).trim()
fn argument(s: []const u8) error{StringIndexOutOfBounds}![]const u8 {
    const space = std.mem.indexOfScalar(u8, s, ' ') orelse return error.StringIndexOutOfBounds;
    return trim(s[space..]);
}

// String.split(" "): trailing empty strings are dropped, unless there is no space at all.
fn split(arena: std.mem.Allocator, s: []const u8) ![]const []const u8 {
    var parts: std.ArrayList([]const u8) = .empty;
    var it = std.mem.splitScalar(u8, s, ' ');
    while (it.next()) |part| try parts.append(arena, part);
    if (parts.items.len > 1) {
        while (parts.items.len > 0 and parts.items[parts.items.len - 1].len == 0) _ = parts.pop();
    }
    return parts.items;
}

// Character.toLowerCase for ASCII, Latin-1 and the Kelvin sign (port/DIVERGENCES.md).
fn lowerChar(c: u21) u21 {
    return switch (c) {
        'A'...'Z', 0xc0...0xd6, 0xd8...0xde => c + 32,
        0x212a => 'k',
        else => c,
    };
}

fn toLowerCase(arena: std.mem.Allocator, s: []const u8) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    var it: java.string.Utf16Iterator = .{ .bytes = s };
    var i: usize = 0;
    while (i < s.len) {
        const start = i;
        _ = it.next();
        if (it.pending_low != null) _ = it.next();
        i = it.i;
        const cp = std.unicode.wtf8Decode(s[start..i]) catch {
            try out.appendSlice(arena, s[start..i]);
            continue;
        };
        // The one char whose lower case is two chars.
        if (cp == 0x130) {
            try out.appendSlice(arena, "i\u{307}");
            continue;
        }
        var buf: [4]u8 = undefined;
        const n = try std.unicode.wtf8Encode(lowerChar(cp), &buf);
        try out.appendSlice(arena, buf[0..n]);
    }
    return out.items;
}

// Also folds the long s and the dotless i, whose upper cases are S and I.
fn foldChar(c: u16) u21 {
    return switch (c) {
        0x17f => 's',
        0x130, 0x131 => 'i',
        else => lowerChar(c),
    };
}

fn equalsIgnoreCase(a: []const u8, b: []const u8) bool {
    var x: java.string.Utf16Iterator = .{ .bytes = a };
    var y: java.string.Utf16Iterator = .{ .bytes = b };
    while (true) {
        const c = x.next() orelse return y.next() == null;
        const d = y.next() orelse return false;
        if (foldChar(c) != foldChar(d)) return false;
    }
}
