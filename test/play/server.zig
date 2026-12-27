//! Plays a session (a script of packets and console lines) in the whole server, with connections and
//! a clock of its own, and writes for each tick what it sent, its log, the worlds and the players.
//! ../oracle/game.sh does the same with the real server, and ../oracle/compare-game.sh compares.
//!
//!     play-server <script> <server folder> <trace> [first tick to write out in full] [last]

const std = @import("std");

const java = @import("java");
const mc = @import("mc");
const oop = java.oop;

const Entity = mc.Entity;
const EntityPlayerMP = mc.EntityPlayerMP;
const MathHelper = mc.MathHelper;
const MinecraftServer = mc.MinecraftServer;
const NetLoginHandler = mc.NetLoginHandler;
const NetworkManager = mc.NetworkManager;

const trace = @import("trace.zig");

const gpa = std.heap.smp_allocator;

var server: *MinecraftServer = undefined;
var script: []const []const u8 = &.{};
var at: usize = 0;
var tick: i32 = 0;
var left: i32 = 0;
var dump_from: i32 = -1;
var dump_to: i32 = -1;
var out: *std.Io.Writer = undefined;
var conns: std.ArrayList(*Conn) = .empty;

// The clock.
var nanos: i64 = 0;
const epoch_ms = 1300000000000;

fn now(_: ?*anyopaque, clock: std.Io.Clock) std.Io.Timestamp {
    if (clock == .real and Boot.drifts > 0) {
        Boot.drifts -= 1;
        nanos += Boot.drift * std.time.ns_per_ms;
    }
    return .{ .nanoseconds = if (clock == .real) @as(i96, epoch_ms) * std.time.ns_per_ms + nanos else nanos + 1000000000 };
}

var interrupted = false; // the next sleep is broken off

fn sleep(_: ?*anyopaque, timeout: std.Io.Timeout) std.Io.Cancelable!void {
    if (interrupted) {
        interrupted = false;
        return error.Canceled;
    }
    switch (timeout) {
        .duration => |d| {
            nanos += @intCast(d.raw.nanoseconds);
            // A server that cannot tick only reads its console, every 10 ms.
            if (d.raw.nanoseconds == 10 * std.time.ns_per_ms) idle() catch |e| std.debug.panic("{t}", .{e});
        },
        else => {},
    }
}

/// Before the server starts: the lines `boot ...` of server-start-*.
const Boot = struct {
    const Option = enum { main, window, memory, clock, bind, busy, halt, print, file };

    var whole = false;
    var args: ?[]const []const u8 = null; // the arguments of the program, if it is started by them
    var no_window = false;
    var drift: i64 = 0; // so many milliseconds the clock moves each time it is asked
    var drifts: i32 = 0; // and how many more times it does
    var halt: ?[]const u8 = null; // the line of the log at which somebody closes the window,
    var halt_at: i32 = 1; // the first time it comes, the second...
    var printing = false;

    /// Does what the lines say and gives the rest of the script. The folder of the server is the current one.
    fn take(io: std.Io, text: []const u8) ![]const u8 {
        var rest: std.ArrayList(u8) = .empty;
        var it = std.mem.tokenizeScalar(u8, text, '\n');
        while (it.next()) |l| {
            if (!std.mem.startsWith(u8, l, "boot ")) {
                try rest.print(gpa, "{s}\n", .{l});
                continue;
            }
            whole = true;
            var w: std.ArrayList([]const u8) = .empty;
            var parts = std.mem.splitScalar(u8, l, ' ');
            while (parts.next()) |part| try w.append(gpa, part);
            switch (std.meta.stringToEnum(Option, w.items[1]) orelse return error.UnknownOption) {
                .main => args = w.items[2..],
                .window => {
                    MinecraftServer.init_gui = window;
                    no_window = w.items.len > 2;
                },
                .memory => MinecraftServer.max_memory = try std.fmt.parseInt(i64, w.items[2], 10),
                .clock => {
                    drift = try std.fmt.parseInt(i64, w.items[2], 10);
                    drifts = try std.fmt.parseInt(i32, w.items[3], 10);
                },
                .bind => {}, // here the server always listens
                // Another rosebed has the port.
                .busy => {
                    const address: std.Io.net.IpAddress = .{ .ip4 = .loopback(try std.fmt.parseInt(u16, w.items[2], 10)) };
                    _ = try address.listen(io, .{ .reuse_address = true });
                },
                .halt => {
                    halt = try gpa.dupe(u8, w.items[2]);
                    std.mem.replaceScalar(u8, @constCast(halt.?), '_', ' ');
                    if (w.items.len > 3) halt_at = try std.fmt.parseInt(i32, w.items[3], 10);
                },
                .print => printing = true,
                .file => try file(io, w.items[2], w.items[3]),
            }
        }
        return rest.items;
    }

    /// Writes the bytes, in hex, of a file in the folder of the server.
    fn file(io: std.Io, path: []const u8, hex: []const u8) !void {
        const data = try gpa.alloc(u8, hex.len / 2);
        defer gpa.free(data);
        _ = try std.fmt.hexToBytes(data, hex);
        if (std.fs.path.dirname(path)) |dir| try std.Io.Dir.cwd().createDirPath(io, dir);
        try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = path, .data = data });
    }

    fn window(_: *MinecraftServer) anyerror!void {
        try out.writeAll("window\n");
        if (no_window) return error.Headless;
    }

    fn start(made: *MinecraftServer) anyerror!void {
        server = made;
        try server.func_6022_a(.from(Observer, &observer));
        server.run();
    }

    fn exit(_: u8) noreturn {
        finish(server);
    }
};

var observer: Observer = .{};

fn finish(made: ?*MinecraftServer) noreturn {
    if (Boot.whole) {
        if (made) |s| out.print("stopped {}\n", .{s.server_stopped}) catch {} else out.writeAll("stopped -\n") catch {};
    }
    out.writeAll("end\n") catch {};
    out.flush() catch {};
    std.process.exit(0);
}

/// A player's end of a connection.
const Conn = struct {
    typed: std.Io.Writer.Allocating = .init(gpa),
    in: std.Io.Reader = .fixed(""),
    ended: bool = false,
    sent: std.Io.Writer.Allocating = .init(gpa),
    net: *NetworkManager = undefined,
    hash: i64 = 0,
    packets: i32 = 0,

    fn receive(c: *Conn) !void {
        const bytes = try c.typed.toOwnedSlice();
        defer gpa.free(bytes);
        c.in = .fixed(bytes);
        while ((c.in.bufferedLen() > 0 or c.ended) and c.net.isRunning()) if (!c.net.readNetworkPacket()) break;
    }

    fn collect(c: *Conn, full: bool) !void {
        if (!c.net.isRunning()) return;
        while (c.net.sendNetworkPacket()) {}
        try c.note(c.sent.written(), full);
        c.sent.clearRetainingCapacity();
    }

    /// Notes the packets of `bytes`, with the chunks uncompressed.
    fn note(c: *Conn, bytes: []const u8, full: bool) !void {
        var in: std.Io.Reader = .fixed(bytes);
        while (in.bufferedLen() > 0) {
            const from = in.seek;
            if (try NetworkManager.Packet.readPacket(gpa, &in, false)) |p| p.release();
            var packet = bytes[from..in.seek];
            var plain: [16 * 128 * 16 * 5 / 2 + 18]u8 = undefined;
            if (packet[0] == 0x33) {
                if (full) try out.print("  stream {d} {x}\n", .{ packet.len, @as(u64, @bitCast(hashBytes(0, packet))) });
                @memcpy(plain[0..14], packet[0..14]);
                // A small region that does not compress is cut off, which is no error.
                packet = plain[0 .. 14 + try java.Inflater.inflate(packet[18..], plain[14..])];
            }
            c.hash = hashBytes(c.hash, packet);
            c.packets += 1;
            if (full) {
                try out.print("  sent {d} {d} ", .{ std.mem.indexOfScalar(*Conn, conns.items, c).?, packet[0] });
                for (packet[1..@min(packet.len, 120)]) |b| try out.print("{x:0>2}", .{b});
                try out.print(" #{x}\n", .{@as(u64, @bitCast(hashBytes(0, packet)))});
            }
        }
    }
};

// Java's bytes have a sign.
fn hashBytes(start: i64, bytes: []const u8) i64 {
    var h = start;
    for (bytes) |b| h = h *% 31 +% @as(i8, @bitCast(b));
    return h;
}

fn log(level: MinecraftServer.Level, message: []const u8) void {
    // What an exception says is each language's own.
    const failure = std.mem.startsWith(u8, message, "Failed to") or std.mem.startsWith(u8, message, "Unexpected exception");
    const end = if (failure) std.mem.indexOfScalar(u8, message, ':') else null;
    out.print("log {s} {s}\n", .{ switch (level) {
        .info => "INFO",
        .warning => "WARNING",
        .severe => "SEVERE",
    }, message[0 .. end orelse message.len] }) catch {};
    if (Boot.halt) |line| if (std.mem.startsWith(u8, message, line)) {
        Boot.halt_at -= 1;
        if (Boot.halt_at == 0) server.initiateShutdown();
    };
}

// The classes with a logger of their own write here unless told otherwise.
pub const std_options: std.Options = .{ .logFn = logAny };

fn logAny(comptime level: std.log.Level, comptime scope: @EnumLiteral(), comptime format: []const u8, args: anytype) void {
    var buffer: [1024]u8 = undefined;
    const message = std.fmt.bufPrint(&buffer, format, args) catch &buffer;
    if (scope == .stack_trace) return std.debug.print("{s}\n", .{message});
    if (scope == .stdout) {
        if (Boot.printing) out.print("print {s}\n", .{message}) catch {};
        return;
    }
    // These the Java prints elsewhere.
    if (std.mem.startsWith(u8, message, "network: ") or std.mem.eql(u8, message, "Reached end of stream")) return;
    log(switch (level) {
        .info, .debug => .info,
        .warn => .warning,
        .err => .severe,
    }, message);
}

fn chunks() !void {
    for (server.world_mngr) |w| {
        var all: i64 = 0;
        const list = w.chunk_provider_server.?.field_727_f.items;
        for (list) |c| {
            var h: i64 = c.x_position *% @as(i64, 31) +% c.z_position;
            inline for (.{ c.blocks, c.data.data, c.skylight_map.data, c.blocklight_map.data, c.height_map }) |part| {
                for (part) |v| h = h *% 31 +% @as(i8, @bitCast(v));
            }
            if (tick >= dump_from and tick <= dump_to) try out.print("chunk {d} {d} {x} {}\n", .{ c.x_position, c.z_position, @as(u64, @bitCast(h)), c.is_terrain_populated });
            all = all *% 1000003 +% h;
        }
        try out.print("chunks {d} {x}\n", .{ list.len, @as(u64, @bitCast(all)) });
    }
}

fn player(n: i32) ?*EntityPlayerMP {
    var buffer: [16]u8 = undefined;
    const name = std.fmt.bufPrint(&buffer, "P{d}", .{n}) catch unreachable;
    for (server.config_manager.?.player_entities.items) |p| if (std.mem.eql(u8, p.base.username, name)) return p;
    return null;
}

fn nearest(e: *Entity) ?*Entity {
    var best: ?*Entity = null;
    for (e.world_obj.?.loaded_entity_list.items) |o| {
        if (o != e and o.kind != .item and (best == null or o.getDistanceSqToEntity(e) < best.?.getDistanceSqToEntity(e))) best = o;
    }
    return best;
}

fn worldText(w: *mc.World) !struct { []const u8, u64 } {
    trace.log = .empty;
    trace.worldState(w);
    const text = try trace.log.toOwnedSlice(gpa);
    var h: i64 = 0;
    for (text) |b| h = h *% 31 +% b;
    return .{ text, @bitCast(h) };
}

fn playerLine(p: *EntityPlayerMP) !void {
    const e = oop.cast(Entity, p);
    const inventory = &p.base.inventory;
    var buffer: [64]u8 = undefined;
    trace.log = .empty;
    trace.text("player ", .{});
    trace.line(p.base.username, .{ e.entity_id, e.pos_x, e.pos_y, e.pos_z, e.rotation_yaw, e.rotation_pitch, "hp", p.base.base.health, e.air, e.fire, e.on_ground, "dim", p.base.dimension, "chunks", p.loaded_chunks.items.len, "inv", inventory.current_item });
    trace.log.items.len -= 1;
    trace.contents(.from(mc.InventoryPlayer, inventory));
    trace.text(" {s}\n", .{trace.stackText(&buffer, inventory.getItemStack())});
    try out.writeAll(trace.log.items);
    trace.log.clearAndFree(gpa);
}

/// The end of a tick: IUpdatePlayerListBox runs after everything but the console.
const Observer = struct {
    pub fn update(_: *Observer) void {
        endOfTick() catch |e| std.debug.panic("{t}", .{e});
    }
};

fn endOfTick() !void {
    const full = tick >= dump_from and tick <= dump_to;
    for (conns.items) |c| try c.collect(full);
    const over = try worldText(&server.world_mngr[0].base);
    defer gpa.free(over[0]);
    const nether = try worldText(&server.world_mngr[1].base);
    defer gpa.free(nether[0]);
    _ = java.Math.random();
    try out.print("frame {d} world {x} {x} {d}", .{ tick, over[1], nether[1], java.Math.random_source.seed });
    for (conns.items) |c| try out.print(" sent {d}:{x}", .{ c.packets, @as(u64, @bitCast(c.hash)) });
    try out.writeAll("\n");
    for (server.config_manager.?.player_entities.items) |p| try playerLine(p);
    if (full) try out.print("{s}nether\n{s}", .{ over[0], nether[0] });
    tick += 1;
    try next();
}

/// What stands for a tick when the server cannot tick.
fn idle() !void {
    try out.print("idle {d}\n", .{tick});
    tick += 1;
    try next();
}

/// The commands of the script whose time has come.
fn next() !void {
    Boot.drifts = 0; // only while it starts: the packets are dated by another clock
    if (left > 0) left -= 1;
    while (left == 0 and at < script.len) {
        const l = script[at];
        at += 1;
        command(l) catch |e| std.debug.panic("{s}: {t}", .{ l, e });
    }
    for (conns.items) |c| try c.receive();
    if (left == 0) server.initiateShutdown();
}

const Command = enum { f, hash, skip, interrupt, close, file, cmd, conn, end, send, give, hp, time, tp, put, fill, spawn };

fn command(l: []const u8) !void {
    var words: [32][]const u8 = undefined;
    var n: [32]i32 = @splat(0);
    var count: usize = 0;
    var it = std.mem.splitScalar(u8, l, ' ');
    while (it.next()) |w| : (count += 1) {
        words[count] = w;
        n[count] = std.fmt.parseInt(i32, w, 10) catch 0;
    }
    const what = std.meta.stringToEnum(Command, words[0]) orelse return error.UnknownCommand;
    switch (what) {
        .f => left = n[1],
        .hash => try chunks(),
        // The clock of the system is set, the thread's next sleep is broken off, and the window is closed.
        .skip => nanos += @as(i64, n[1]) * std.time.ns_per_ms,
        .interrupt => interrupted = true,
        .close => server.initiateShutdown(),
        .file => try Boot.file(server.io, words[1], if (count > 2) words[2] else ""),
        .cmd => try server.addCommand(l[4..], .from(MinecraftServer, server)),
        .conn => {
            const c = try gpa.create(Conn);
            c.* = .{};
            const login = try gpa.create(NetLoginHandler);
            login.* = .{ .gpa = gpa, .mc_server = server };
            c.net = try .initStreams(gpa, server.io, &c.in, &c.sent.writer, login.netHandler());
            c.net.remote_socket_address = .{ .ip4 = .loopback(@intCast(40000 + conns.items.len)) };
            // Nothing closes the connection two seconds after a kick.
            c.net.close_thread = undefined;
            login.net_manager = c.net;
            try conns.append(gpa, c);
            try server.network_server.?.func_716_a(login);
        },
        .end => conns.items[@intCast(n[1])].ended = true,
        .send => try typePacket(conns.items[@intCast(n[1])], player(n[1]), words[2..count]),
        else => {
            const p = player(n[1]) orelse return;
            const e = oop.cast(Entity, p);
            const world = e.world_obj.?;
            const x = MathHelper.floorDouble(e.pos_x);
            const y = MathHelper.floorDouble(e.pos_y);
            const z = MathHelper.floorDouble(e.pos_z);
            switch (what) {
                .give => p.base.inventory.main_inventory[@intCast(n[2])] = if (n[3] == 0) null else try trace.newStack(n[3], n[4], n[5]),
                .hp => p.base.base.health = n[2],
                .time => world.setWorldTime(n[2]),
                .tp => try p.player_net_server_handler.teleportTo(center(x + n[2]), e.pos_y + @as(f64, @floatFromInt(n[3])), center(z + n[4]), 0, 0),
                .put => _ = world.setBlockAndMetadataWithNotify(x + n[2], y + n[3], z + n[4], n[5], n[6]),
                .fill => if (world.getBlockTileEntity(x + n[2], y + n[3], z + n[4])) |t| if (trace.inventory(t)) |slots| {
                    if (n[5] < slots.getSizeInventory()) slots.setInventorySlotContents(n[5], try trace.newStack(n[6], n[7], n[8]));
                },
                .spawn => {
                    const made = mc.EntityList.createEntityInWorld(words[2], world).?;
                    made.setLocationAndAngles(center(x + n[3]), @floatFromInt(y + n[4]), center(z + n[5]), 0, 0);
                    _ = world.entityJoinedWorld(made);
                },
                else => unreachable,
            }
        },
    }
}

fn center(v: i32) f64 {
    return @as(f64, @floatFromInt(v)) + 0.5;
}

/// Writes a packet: a letter for the type of each field and its value, x y z from the player's place.
fn typePacket(c: *Conn, p: ?*EntityPlayerMP, fields: []const []const u8) !void {
    const w = &c.typed.writer;
    const e = if (p) |v| oop.cast(Entity, v) else null;
    const px = if (e) |v| v.pos_x else 0;
    const py = if (e) |v| v.pos_y else 70;
    const pz = if (e) |v| v.pos_z else 0;
    for (fields) |field| {
        const v = field[1..];
        const number = std.fmt.parseInt(i64, v, 10) catch 0;
        const real = std.fmt.parseFloat(f64, v) catch 0;
        switch (field[0]) {
            'b' => try byte(w, number),
            's' => try w.writeInt(i16, @truncate(number), .big),
            'i' => try w.writeInt(i32, @truncate(number), .big),
            'l' => try w.writeInt(i64, number, .big),
            'f' => try w.writeInt(u32, @bitCast(try std.fmt.parseFloat(f32, v)), .big),
            'd' => try double(w, real),
            't' => {
                try w.writeInt(i16, @intCast(v.len), .big);
                for (v) |ch| try w.writeInt(u16, if (ch == '_') ' ' else ch, .big);
            },
            'X' => try double(w, px + real),
            'Y' => try double(w, py + real),
            'Z' => try double(w, pz + real),
            'x' => try w.writeInt(i32, MathHelper.floorDouble(px) + @as(i32, @intCast(number)), .big),
            'y' => try byte(w, MathHelper.floorDouble(py) + number),
            'h' => try w.writeInt(i16, @truncate(MathHelper.floorDouble(py) + number), .big),
            'z' => try w.writeInt(i32, MathHelper.floorDouble(pz) + @as(i32, @intCast(number)), .big),
            'I' => try w.writeInt(i32, if (e) |v2| v2.entity_id else 0, .big),
            'E' => try w.writeInt(i32, if (e) |v2| if (nearest(v2)) |o| o.entity_id else 0 else 0, .big),
            'W' => try byte(w, if (p) |v2| v2.base.crafting_inventory.?.window_id else 0),
            'H' => if (if (p) |v2| v2.base.inventory.getCurrentItem() else null) |s| {
                try w.writeInt(i16, @truncate(s.item_id), .big);
                try byte(w, s.stack_size);
                try w.writeInt(i16, @truncate(s.getItemDamage()), .big);
            } else try w.writeInt(i16, -1, .big),
            else => return error.UnknownField,
        }
    }
}

fn byte(w: *std.Io.Writer, v: i64) !void {
    try w.writeInt(i8, @truncate(v), .big);
}

fn double(w: *std.Io.Writer, v: f64) !void {
    try w.writeInt(u64, @bitCast(v), .big);
}

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len < 4) std.process.fatal("usage: play-server <script> <server folder> <trace> [first tick] [last]", .{});
    var vtable = init.io.vtable.*;
    vtable.now = now;
    vtable.sleep = sleep;
    const io: std.Io = .{ .userdata = init.io.userdata, .vtable = &vtable };

    var lines: std.ArrayList([]const u8) = .empty;
    const text = try std.Io.Dir.cwd().readFileAlloc(io, args[1], gpa, .unlimited);
    var buffer: [1 << 16]u8 = undefined;
    var writer = (try std.Io.Dir.cwd().createFile(io, args[3], .{})).writerStreaming(io, &buffer);
    out = &writer.interface;
    // As in Java, the server's folder is the current one: the log has the names of its files.
    try std.process.setCurrentPath(io, args[2]);
    const whole = try Boot.take(io, text);
    const start = if (std.mem.startsWith(u8, whole, "start\n")) 0 else std.mem.indexOf(u8, whole, "\nstart\n").? + 1;
    var it = std.mem.tokenizeScalar(u8, whole[start + "start\n".len ..], '\n');
    while (it.next()) |l| try lines.append(gpa, l);
    script = lines.items;
    try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = "server.properties", .data = whole[0..start] });
    if (args.len > 5) {
        dump_from = try std.fmt.parseInt(i32, args[4], 10);
        dump_to = try std.fmt.parseInt(i32, args[5], 10);
    }

    mc.Items.clinit();
    mc.BiomeGenBase.clinit();
    mc.ChunkBlockMap.clinit();
    mc.StatList.init();
    java.Random.unseeded_count.store(1, .monotonic);
    MinecraftServer.logger = log;
    MinecraftServer.start = Boot.start;
    MinecraftServer.exit = Boot.exit;
    if (Boot.args) |words| {
        MinecraftServer.main(gpa, io, words);
        finish(null);
    }
    var made: MinecraftServer = .init(gpa, io);
    try Boot.start(&made);
}
