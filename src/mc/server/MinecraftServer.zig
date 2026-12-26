const std = @import("std");

const java = @import("java");

const EntityPlayerMP = @import("../world/ItemInWorldManager.zig").EntityPlayerMP;
const ItemInWorldManager = @import("../world/ItemInWorldManager.zig");
const NetworkListenThread = @import("../net/NetworkListenThread.zig");
const NetServerHandler = @import("../net/NetServerHandler.zig");
const NetworkManager = @import("../net/NetworkManager.zig");
const Packet4UpdateTime = @import("../net/Packet4UpdateTime.zig");
const StatList = @import("../stats/StatList.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const ConvertProgressUpdater = @import("../util/ConvertProgressUpdater.zig");
const ICommandListener = @import("../util/ICommandListener.zig");
const IProgressUpdate = @import("../util/IProgressUpdate.zig");
const IUpdatePlayerListBox = @import("../util/IUpdatePlayerListBox.zig");
const PropertyManager = @import("../util/PropertyManager.zig");
const ServerCommand = @import("../util/ServerCommand.zig");
const Vec3D = @import("../util/Vec3D.zig");
const ISaveFormat = @import("../world/ISaveFormat.zig");
const ISaveHandler = @import("../world/ISaveHandler.zig");
const IWorldAccess = @import("../world/IWorldAccess.zig");
const SaveConverterMcRegion = @import("../world/SaveConverterMcRegion.zig");
const SaveOldDir = @import("../world/SaveOldDir.zig");
const WorldManager = @import("../world/WorldManager.zig");
const WorldServer = @import("../world/WorldServer.zig");
const WorldServerMulti = @import("../world/WorldServerMulti.zig");
const ConsoleCommandHandler = @import("ConsoleCommandHandler.zig");
const EntityTracker = @import("EntityTracker.zig");
const ServerConfigurationManager = @import("ServerConfigurationManager.zig");

const Class = @This();

/// What the classes that are not ported yet do for the server, and what a test overrides.
pub const Hooks = struct {
    ptr: *anyopaque,
    vtable: *const VTable,

    pub const VTable = struct {
        initiateShutdown: ?*const fn (*anyopaque) void = null,
        func_30006_w: ?*const fn (*anyopaque, *WorldServer) void = null,
        newPlayer: ?*const fn (*anyopaque, *WorldServer, []const u8, ItemInWorldManager) anyerror!*EntityPlayerMP = null,
    };
};

pub const Level = enum { info, warning, severe };

fn logDefault(level: Level, message: []const u8) void {
    switch (level) {
        .info => std.log.info("{s}", .{message}),
        .warning => std.log.warn("{s}", .{message}),
        .severe => std.log.err("{s}", .{message}),
    }
}

// Where Java prints the stack trace of an exception and goes on.
const stack_trace = std.log.scoped(.stack_trace);

/// Runtime.maxMemory(): Java's answer when there is no limit, unless the platform has one.
pub var max_memory: i64 = std.math.maxInt(i64);
/// Opens ServerGUI's window. Null where Java would be headless.
pub var init_gui: ?*const fn (*Class) anyerror!void = null;
/// Starts ThreadServerApplication.
pub var start: *const fn (*Class) anyerror!void = startThread;
/// System.exit.
pub var exit: *const fn (u8) noreturn = std.process.exit;

/// java: MinecraftServer.<clinit>()V
pub var logger: *const fn (Level, []const u8) void = logDefault;
pub var field_6037_b: java.HashMap([]const u8, i32, java.StringContext) = .empty;

// Owns the command strings and everything that startServer makes.
gpa: std.mem.Allocator = std.heap.smp_allocator,
io: std.Io = undefined,
/// Where the game's relative paths resolve.
directory: []const u8 = ".",
hooks: ?Hooks = null,
network_server: ?*NetworkListenThread = null,
property_manager_obj: *PropertyManager = undefined,
world_mngr: []const *WorldServer = &.{},
/// The length of Java's worldMngr, which holds nulls for the worlds not made yet; null before the array itself.
world_slots: ?usize = null,
config_manager: ?*ServerConfigurationManager = null,
command_handler: ?ConsoleCommandHandler = null,
server_running: bool = true,
server_stopped: bool = false,
death_time: i32 = 0,
current_task: ?[]const u8 = null,
percent_done: i32 = 0,
field_9010_p: std.ArrayList(IUpdatePlayerListBox) = .empty,
commands: std.ArrayList(ServerCommand) = .empty,
commands_lock: std.Io.Mutex = .init,
entity_tracker: [2]?*EntityTracker = .{ null, null },
online_mode: bool = false,
spawn_peaceful_mobs: bool = false,
pvp_on: bool = false,
allow_flight: bool = false,
world_storage: [2]*WorldServer = undefined,
world_managers: [2]WorldManager = undefined,
// The worlds of world_storage that startServer made.
owned_worlds: usize = 0,
save_format: ?SaveConverterMcRegion = null,
save_old_dir: ?SaveOldDir = null,
owned_property_manager: ?PropertyManager = null,

/// java: MinecraftServer.<init>()V
pub fn init(gpa: std.mem.Allocator, io: std.Io) Class {
    // ThreadSleepForever only works around the Windows timer resolution.
    return .{ .gpa = gpa, .io = io };
}

/// Frees what the server made; worlds that a test put there stay with it.
pub fn deinit(self: *Class) void {
    if (self.network_server) |n| n.deinit();
    for (self.entity_tracker) |tracker| if (tracker) |t| t.deinit();
    if (self.config_manager) |m| m.deinit();
    // The second world borrows from the first.
    while (self.owned_worlds > 0) {
        self.owned_worlds -= 1;
        const world = self.world_storage[self.owned_worlds];
        if (self.owned_worlds == 0) world.destroy() else java.oop.cast(WorldServerMulti, &world.base).destroy();
    }
    if (self.save_old_dir) |*s| s.deinit();
    if (self.save_format) |*s| s.deinit();
    if (self.owned_property_manager) |*p| p.deinit();
    for (self.commands.items) |command| self.gpa.free(command.command);
    self.commands.deinit(self.gpa);
    self.field_9010_p.deinit(self.gpa);
}

fn logf(level: Level, comptime fmt: []const u8, args: anytype) void {
    var buf: [512]u8 = undefined;
    logger(level, std.fmt.bufPrint(&buf, fmt, args) catch &buf);
}

fn currentTimeMillis(self: *Class) i64 {
    return @intCast(@divFloor(std.Io.Clock.now(.real, self.io).nanoseconds, std.time.ns_per_ms));
}

fn nanoTime(self: *Class) i64 {
    return @truncate(std.Io.Clock.now(.awake, self.io).nanoseconds);
}

/// java: MinecraftServer.startServer()Z
pub fn startServer(self: *Class) !bool {
    var arena_state: std.heap.ArenaAllocator = .init(self.gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    self.command_handler = .init(self.gpa, self);
    // ThreadCommandReader and ConsoleLogManager belong to the application, which feeds addCommand.
    logger(.info, "Starting minecraft server version Beta 1.7.3");
    if (@divTrunc(@divTrunc(max_memory, 1024), 1024) < 512) {
        logger(.warning, "**** NOT ENOUGH RAM!");
        logger(.warning, "To start the server with more ram, launch it as \"java -Xmx1024M -Xms1024M -jar minecraft_server.jar\"");
    }

    logger(.info, "Loading properties");
    self.owned_property_manager = try .init(self.gpa, self.io, try self.getFile(arena, "server.properties"));
    self.property_manager_obj = &self.owned_property_manager.?;
    const properties = self.property_manager_obj;
    const var2 = try arena.dupe(u8, try properties.getStringProperty("server-ip", ""));
    self.online_mode = try properties.getBooleanProperty("online-mode", true);
    self.spawn_peaceful_mobs = try properties.getBooleanProperty("spawn-animals", true);
    self.pvp_on = try properties.getBooleanProperty("pvp", true);
    self.allow_flight = try properties.getBooleanProperty("allow-flight", false);
    var var3: ?std.Io.net.IpAddress = null;
    if (var2.len > 0) {
        var3 = try getByName(self.io, var2);
    }

    const var4 = try properties.getIntProperty("server-port", 25565);
    logf(.info, "Starting Minecraft server on {s}:{d}", .{ if (var2.len == 0) "*" else var2, var4 });

    self.network_server = NetworkListenThread.init(self.gpa, self.io, self, var3, var4) catch |e| switch (e) {
        error.IllegalArgument, error.OutOfMemory => return e,
        else => {
            logger(.warning, "**** FAILED TO BIND TO PORT!");
            logf(.warning, "The exception was: {s}", .{bindFailure(e)});
            logger(.warning, "Perhaps a server is already running on that port?");
            return false;
        },
    };

    if (!self.online_mode) {
        logger(.warning, "**** SERVER IS RUNNING IN OFFLINE/INSECURE MODE!");
        logger(.warning, "The server will make no attempt to authenticate usernames. Beware.");
        logger(.warning, "While this makes the game possible to play without internet access, it also opens up the ability for hackers to connect with any username they choose.");
        logger(.warning, "To change this, set \"online-mode\" to \"true\" in the server.settings file.");
    }

    self.config_manager = try ServerConfigurationManager.init(self.gpa, self);
    self.entity_tracker[0] = try EntityTracker.init(self.gpa, self, 0);
    self.entity_tracker[1] = try EntityTracker.init(self.gpa, self, -1);
    const var5 = self.nanoTime();
    const var7 = try arena.dupe(u8, try properties.getStringProperty("level-name", "world"));
    const var8 = try arena.dupe(u8, try properties.getStringProperty("level-seed", ""));
    var random: java.Random = .initUnseeded();
    var var9 = random.nextLong();
    if (var8.len > 0) var9 = parseSeed(var8);

    logf(.info, "Preparing level \"{s}\"", .{var7});
    self.save_format = try .init(self.gpa, self.io, self.directory);
    try self.initWorld(self.save_format.?.base.interface(), var7, var9);
    logf(.info, "Done ({d}ns)! For help, type \"help\" or \"?\"", .{self.nanoTime() -% var5});
    return true;
}

// InetAddress.getByName: an address, or the first one of a host, IPv4 before IPv6.
fn getByName(io: std.Io, host: []const u8) !std.Io.net.IpAddress {
    const net = std.Io.net;
    if (net.IpAddress.parse(host, 0)) |address| return address else |_| {}
    if (net.IpAddress.resolve(io, host, 0)) |address| return address else |_| {}
    const name: net.HostName = try .init(host);
    for ([_]net.IpAddress.Family{ .ip4, .ip6 }) |family| {
        var storage: [64]net.HostName.LookupResult = undefined;
        var results: std.Io.Queue(net.HostName.LookupResult) = .init(&storage);
        var canonical: [net.HostName.max_len]u8 = undefined;
        name.lookup(io, &results, .{ .port = 0, .canonical_name_buffer = &canonical, .family = family }) catch continue;
        while (results.getOne(io)) |result| switch (result) {
            .address => |address| return address,
            .canonical_name => {},
        } else |_| {}
    }
    return error.UnknownHostName;
}

// The toString() of what ServerSocket throws, as Java 8 has it on Linux.
fn bindFailure(e: anyerror) []const u8 {
    return switch (e) {
        error.AddressInUse => "java.net.BindException: Address already in use (Bind failed)",
        error.AddressUnavailable => "java.net.BindException: Cannot assign requested address (Bind failed)",
        error.AccessDenied, error.PermissionDenied => "java.net.BindException: Permission denied (Bind failed)",
        else => @errorName(e),
    };
}

// The try block of startServer around level-seed.
pub fn parseSeed(text: []const u8) i64 {
    return java.int.parseLong(text) catch java.string.hashCode(text);
}

/// java: MinecraftServer.initWorld(LISaveFormat;Ljava/lang/String;J)V
fn initWorld(self: *Class, var1: ISaveFormat, var2: []const u8, var3: i64) !void {
    if (try var1.isOldMapFormat(var2)) {
        logger(.info, "Converting map!");
        var progress: ConvertProgressUpdater = .init(self.io, self);
        _ = try var1.convertMapFormat(var2, IProgressUpdate.from(ConvertProgressUpdater, &progress));
    }

    self.world_mngr = self.world_storage[0..0];
    self.world_slots = self.world_storage.len;
    self.save_old_dir = try .init(self.gpa, self.io, self.directory, var2, true);
    const var5 = ISaveHandler.from(SaveOldDir, &self.save_old_dir.?);

    var var6: usize = 0;
    while (var6 < self.world_storage.len) : (var6 += 1) {
        const dimension: i32 = if (var6 == 0) 0 else -1;
        self.world_storage[var6] = if (var6 == 0)
            try WorldServer.init(self.gpa, self.io, self, var5, var2, dimension, var3)
        else
            &(try WorldServerMulti.init(self.gpa, self.io, self, var5, var2, dimension, var3, self.world_storage[0])).base;
        self.owned_worlds = var6 + 1;
        self.world_mngr = self.world_storage[0 .. var6 + 1];

        const world = self.world_storage[var6];
        self.world_managers[var6] = .init(self, world);
        world.base.addWorldAccess(.from(WorldManager, &self.world_managers[var6]));
        world.base.difficulty_setting = if (try self.property_manager_obj.getBooleanProperty("spawn-monsters", true)) 1 else 0;
        world.base.setAllowedMobSpawns(try self.property_manager_obj.getBooleanProperty("spawn-monsters", true), self.spawn_peaceful_mobs);
        self.config_manager.?.setPlayerManager(self.world_mngr);
    }

    const var18: i32 = 196;
    var var7 = self.currentTimeMillis();

    var var9: usize = 0;
    while (var9 < self.world_mngr.len) : (var9 += 1) {
        logf(.info, "Preparing start region for level {d}", .{var9});
        if (var9 == 0 or try self.property_manager_obj.getBooleanProperty("allow-nether", true)) {
            const var10 = self.world_mngr[var9];
            const var11 = var10.base.getSpawnPoint();

            var var12: i32 = -var18;
            while (var12 <= var18 and self.server_running) : (var12 += 16) {
                var var13: i32 = -var18;
                while (var13 <= var18 and self.server_running) : (var13 += 16) {
                    const var14 = self.currentTimeMillis();
                    if (var14 < var7) {
                        var7 = var14;
                    }

                    if (var14 > var7 +% 1000) {
                        const var16 = (var18 * 2 + 1) * (var18 * 2 + 1);
                        const var17 = (var12 + var18) * (var18 * 2 + 1) + var13 + 1;
                        self.outputPercentRemaining("Preparing spawn area", java.int.idiv(var17 * 100, var16));
                        var7 = var14;
                    }

                    _ = try var10.chunk_provider_server.?.loadChunk(var10.base.gpa, java.int.ishr(var11.x +% var12, 4), java.int.ishr(var11.z +% var13, 4));

                    while (var10.base.updatingLighting() and self.server_running) {}
                }
            }
        }
    }

    self.clearCurrentTask();
}

/// java: MinecraftServer.outputPercentRemaining(Ljava/lang/String;I)V
pub fn outputPercentRemaining(self: *Class, var1: []const u8, var2: i32) void {
    self.current_task = var1;
    self.percent_done = var2;
    logf(.info, "{s}: {d}%", .{ var1, var2 });
}

/// java: MinecraftServer.clearCurrentTask()V
pub fn clearCurrentTask(self: *Class) void {
    self.current_task = null;
    self.percent_done = 0;
}

/// java: MinecraftServer.saveServerWorld()V
pub fn saveServerWorld(self: *Class) !void {
    logger(.info, "Saving chunks");

    var var1: usize = 0;
    while (var1 < self.world_mngr.len) : (var1 += 1) {
        const var2 = self.world_mngr[var1];
        try var2.base.saveWorld(true, null);
        self.func_30006_w(var2);
    }
    try self.checkWorlds();
}

/// What a loop over worldMngr ends in when the array is not there, or has a world missing.
pub fn checkWorlds(self: *const Class) error{NullPointer}!void {
    const made = self.world_mngr.len;
    if (made < self.world_slots orelse @max(made, 1)) return error.NullPointer;
}

// A test may stand in for the call.
fn func_30006_w(self: *Class, world: *WorldServer) void {
    if (self.hooks) |h| if (h.vtable.func_30006_w) |f| return f(h.ptr, world);
    world.func_30006_w();
}

pub fn newNetServerHandler(self: *Class, net_manager: *NetworkManager, player: *EntityPlayerMP) !*NetServerHandler {
    return NetServerHandler.init(self.gpa, self, net_manager, player);
}

/// java: MinecraftServer.stopServer()V
pub fn stopServer(self: *Class) !void {
    logger(.info, "Stopping server");
    if (self.config_manager) |manager| {
        try manager.savePlayerStates();
    }

    // Java's array is null until initWorld: the NullPointerException leaves serverStopped false.
    if (self.world_mngr.len == 0 and self.world_slots == null) return error.NullPointer;
    // A world that is null is passed over here, but not in saveServerWorld.
    var var1: usize = 0;
    while (var1 < self.world_mngr.len) : (var1 += 1) {
        try self.saveServerWorld();
    }
}

/// java: MinecraftServer.initiateShutdown()V
pub fn initiateShutdown(self: *Class) void {
    if (self.hooks) |h| if (h.vtable.initiateShutdown) |f| return f(h.ptr);
    self.server_running = false;
}

/// java: MinecraftServer.run()V
pub fn run(self: *Class) void {
    self.runServer() catch |e| {
        logf(.severe, "Unexpected exception: {t}", .{e});
        if (@errorReturnTrace()) |trace| std.debug.dumpErrorReturnTrace(trace);
        // Java never gets to print a second one: the process ends first.
        self.idle() catch {};
    };

    if (self.stopServer()) {
        self.server_stopped = true;
    } else |e| {
        stack_trace.err("{t}", .{e});
    }
    exit(0);
}

// The try block of run.
fn runServer(self: *Class) !void {
    if (try self.startServer()) {
        var var1 = self.currentTimeMillis();

        var var3: i64 = 0;
        while (self.server_running) {
            const var5 = self.currentTimeMillis();
            var var7 = var5 -% var1;
            if (var7 > 2000) {
                logger(.warning, "Can't keep up! Did the system time change, or is the server overloaded?");
                var7 = 2000;
            }

            if (var7 < 0) {
                logger(.warning, "Time ran backwards! Did the system time change?");
                var7 = 0;
            }

            var3 +%= var7;
            var1 = var5;
            if (self.world_mngr[0].base.isAllPlayersFullyAsleep()) {
                try self.doTick();
                var3 = 0;
            } else {
                while (var3 > 50) {
                    var3 -= 50;
                    try self.doTick();
                }
            }
            try self.io.sleep(.fromMilliseconds(1), .awake);
        }
    } else {
        try self.idle();
    }
}

// The loop run repeats where the server cannot tick.
fn idle(self: *Class) !void {
    while (self.server_running) {
        try self.commandLineParser();
        self.io.sleep(.fromMilliseconds(10), .awake) catch |e| stack_trace.warn("{t}", .{e});
    }
}

/// java: MinecraftServer.doTick()V
pub fn doTick(self: *Class) !void {
    var var1: std.ArrayList([]const u8) = .empty;
    defer var1.deinit(self.gpa);

    var var2 = field_6037_b.iterator();
    while (var2.next()) |node| {
        const var4 = node.value;
        if (var4 > 0) {
            node.value = var4 - 1;
        } else {
            try var1.append(self.gpa, node.key);
        }
    }

    var var6: usize = 0;
    while (var6 < var1.items.len) : (var6 += 1) {
        _ = field_6037_b.remove(self.gpa, var1.items[var6]);
    }

    AxisAlignedBB.clearBoundingBoxPool();
    Vec3D.initialize();
    self.death_time +%= 1;

    var6 = 0;
    while (var6 < self.world_mngr.len) : (var6 += 1) {
        if (var6 == 0 or try self.property_manager_obj.getBooleanProperty("allow-nether", true)) {
            const var7 = self.world_mngr[var6];
            if (java.int.irem(self.death_time, 20) == 0) {
                const packet = try Packet4UpdateTime.initTime(self.gpa, var7.base.getWorldTime());
                defer packet.base.release();
                try self.config_manager.?.sendPacketToAllPlayersInDimension(&packet.base, var7.base.worldProvider().world_type);
            }

            try var7.base.tick();

            while (var7.base.updatingLighting()) {}

            var7.base.updateEntities();
        }
    }

    self.network_server.?.handleNetworkListenThread();
    try self.config_manager.?.onTick();

    var6 = 0;
    while (var6 < self.entity_tracker.len) : (var6 += 1) {
        try self.entity_tracker[var6].?.updateTrackedEntities();
    }

    var6 = 0;
    while (var6 < self.field_9010_p.items.len) : (var6 += 1) {
        self.field_9010_p.items[var6].update();
    }

    self.commandLineParser() catch |e| logf(.warning, "Unexpected exception while parsing console command: {t}", .{e});
}

/// java: MinecraftServer.addCommand(Ljava/lang/String;LICommandListener;)V
pub fn addCommand(self: *Class, var1: []const u8, var2: ICommandListener) !void {
    const command = try self.gpa.dupe(u8, var1);
    errdefer self.gpa.free(command);
    self.commands_lock.lockUncancelable(self.io);
    defer self.commands_lock.unlock(self.io);
    try self.commands.append(self.gpa, .init(command, var2));
}

fn removeFirstCommand(self: *Class) ?ServerCommand {
    self.commands_lock.lockUncancelable(self.io);
    defer self.commands_lock.unlock(self.io);
    if (self.commands.items.len == 0) return null;
    return self.commands.orderedRemove(0);
}

/// java: MinecraftServer.commandLineParser()V
pub fn commandLineParser(self: *Class) !void {
    while (self.removeFirstCommand()) |var1| {
        defer self.gpa.free(var1.command);
        try self.command_handler.?.handleCommand(var1);
    }
}

/// java: MinecraftServer.func_6022_a(LIUpdatePlayerListBox;)V
pub fn func_6022_a(self: *Class, var1: IUpdatePlayerListBox) !void {
    try self.field_9010_p.append(self.gpa, var1);
}

/// java: MinecraftServer.main([Ljava/lang/String;)V
/// The window the Java opens without `nogui` is not ported: see `init_gui`.
pub fn main(gpa: std.mem.Allocator, io: std.Io, var0: []const []const u8) void {
    StatList.init();

    var var1: Class = .init(gpa, io);
    var1.openAndStart(var0) catch |e| logf(.severe, "Failed to start the minecraft server: {t}", .{e});
}

// The try block of main.
fn openAndStart(self: *Class, var0: []const []const u8) !void {
    if (init_gui) |initGui| {
        if (var0.len == 0 or !std.mem.eql(u8, var0[0], "nogui")) try initGui(self);
    }
    try start(self);
}

fn startThread(self: *Class) anyerror!void {
    const thread = try std.Thread.spawn(.{}, run, .{self});
    // run ends the process.
    thread.join();
}

/// java: MinecraftServer.getFile(Ljava/lang/String;)Ljava/io/File;
/// The caller frees the path.
pub fn getFile(self: *const Class, gpa: std.mem.Allocator, var1: []const u8) ![]u8 {
    if (std.mem.eql(u8, self.directory, ".")) return gpa.dupe(u8, var1);
    return std.fs.path.join(gpa, &.{ self.directory, var1 });
}

/// java: MinecraftServer.log(Ljava/lang/String;)V
pub fn log(_: *Class, var1: []const u8) void {
    logger(.info, var1);
}

/// java: MinecraftServer.logWarning(Ljava/lang/String;)V
pub fn logWarning(_: *Class, var1: []const u8) void {
    logger(.warning, var1);
}

/// java: MinecraftServer.getUsername()Ljava/lang/String;
pub fn getUsername(_: *Class) []const u8 {
    return "CONSOLE";
}

/// java: MinecraftServer.getWorldManager(I)LWorldServer;
pub fn getWorldManager(self: *const Class, var1: i32) *WorldServer {
    return if (var1 == -1) self.world_mngr[1] else self.world_mngr[0];
}

/// java: MinecraftServer.getEntityTracker(I)LEntityTracker;
pub fn getEntityTracker(self: *const Class, var1: i32) *EntityTracker {
    return if (var1 == -1) self.entity_tracker[1].? else self.entity_tracker[0].?;
}

/// java: MinecraftServer.isServerRunning(LMinecraftServer;)Z
pub fn isServerRunning(var0: *const Class) bool {
    return var0.server_running;
}
