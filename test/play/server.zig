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

var server: MinecraftServer = undefined;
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
    return .{ .nanoseconds = if (clock == .real) @as(i96, epoch_ms) * std.time.ns_per_ms + nanos else nanos + 1000000000 };
}

fn sleep(_: ?*anyopaque, timeout: std.Io.Timeout) std.Io.Cancelable!void {
    switch (timeout) {
        .duration => |d| nanos += @intCast(d.raw.nanoseconds),
        else => {},
    }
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
                @memcpy(plain[0..14], packet[0..14]);
                var data: std.Io.Reader = .fixed(packet[18..]);
                var window: [std.compress.flate.max_window_len]u8 = undefined;
                var z: std.compress.flate.Decompress = .init(&data, .zlib, &window);
                packet = plain[0 .. 14 + try z.reader.readSliceShort(plain[14..])];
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
}

// The classes with a logger of their own write here unless told otherwise.
pub const std_options: std.Options = .{ .logFn = logAny };

fn logAny(comptime level: std.log.Level, comptime _: @EnumLiteral(), comptime format: []const u8, args: anytype) void {
    var buffer: [1024]u8 = undefined;
    const message = std.fmt.bufPrint(&buffer, format, args) catch &buffer;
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
    if (left > 0) left -= 1;
    while (left == 0 and at < script.len) {
        const l = script[at];
        at += 1;
        command(l) catch |e| std.debug.panic("{s}: {t}", .{ l, e });
    }
    for (conns.items) |c| try c.receive();
    if (left == 0) server.initiateShutdown();
}

const Command = enum { f, hash, cmd, conn, end, send, give, hp, time, tp, put, fill, spawn };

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
        .cmd => try server.addCommand(l[4..], .from(MinecraftServer, &server)),
        .conn => {
            const c = try gpa.create(Conn);
            c.* = .{};
            const login = try gpa.create(NetLoginHandler);
            login.* = .{ .gpa = gpa, .mc_server = &server };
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
    const whole = try std.Io.Dir.cwd().readFileAlloc(io, args[1], gpa, .unlimited);
    const start = std.mem.indexOf(u8, whole, "start\n").?;
    var it = std.mem.tokenizeScalar(u8, whole[start + "start\n".len ..], '\n');
    while (it.next()) |l| try lines.append(gpa, l);
    script = lines.items;
    try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = try std.Io.Dir.path.join(gpa, &.{ args[2], "server.properties" }), .data = whole[0..start] });
    if (args.len > 5) {
        dump_from = try std.fmt.parseInt(i32, args[4], 10);
        dump_to = try std.fmt.parseInt(i32, args[5], 10);
    }
    var buffer: [1 << 16]u8 = undefined;
    var writer = (try std.Io.Dir.cwd().createFile(io, args[3], .{})).writerStreaming(io, &buffer);
    out = &writer.interface;

    mc.Items.clinit();
    mc.BiomeGenBase.clinit();
    mc.ChunkBlockMap.clinit();
    mc.StatList.init();
    java.Random.unseeded_count.store(1, .monotonic);
    MinecraftServer.logger = log;
    writer.interface.end = 0;
    server = .init(gpa, io);
    server.directory = args[2];
    var observer: Observer = .{};
    try server.func_6022_a(.from(Observer, &observer));
    // run(), but for the end of the process.
    server.runServer() catch |e| try out.print("crash {t}\n", .{e});
    try server.stopServer();
    try out.writeAll("end\n");
    try out.flush();
}
