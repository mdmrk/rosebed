const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Packet = mc.NetworkManager.Packet;
const NetHandler = mc.NetworkManager.NetHandler;
const ItemStack = mc.ItemStack;

const Handler = struct {
    called: []const u8 = "-",

    fn isServerHandler(_: *anyopaque) bool {
        return false;
    }

    fn handleErrorMessage(_: *anyopaque, _: []const u8, _: []const []const u8) void {}

    fn record(comptime name: []const u8, comptime T: type) *const fn (*anyopaque, *T) void {
        return &struct {
            fn handle(ptr: *anyopaque, _: *T) void {
                const self: *Handler = @ptrCast(@alignCast(ptr));
                self.called = name;
            }
        }.handle;
    }

    const vtable: NetHandler.VTable = .{
        .isServerHandler = isServerHandler,
        .handleErrorMessage = handleErrorMessage,
        .handleFlying = record("handleFlying", mc.Packet10Flying),
        .handleBlockDig = record("handleBlockDig", mc.Packet14BlockDig),
        .handlePlace = record("handlePlace", mc.Packet15Place),
        .handleBlockItemSwitch = record("handleBlockItemSwitch", mc.Packet16BlockItemSwitch),
        .handleSleep = record("handleSleep", mc.Packet17Sleep),
        .handleArmAnimation = record("handleArmAnimation", mc.Packet18Animation),
        .handleEntityAction = record("handleEntityAction", mc.Packet19EntityAction),
        .handleLogin = record("handleLogin", mc.Packet1Login),
        .handleHandshake = record("handleHandshake", mc.Packet2Handshake),
        .handleChat = record("handleChat", mc.Packet3Chat),
        .handleUpdateTime = record("handleUpdateTime", mc.Packet4UpdateTime),
        .handlePlayerInventory = record("handlePlayerInventory", mc.Packet5PlayerInventory),
        .handleSpawnPosition = record("handleSpawnPosition", mc.Packet6SpawnPosition),
        .handleUseEntity = record("handleUseEntity", mc.Packet7UseEntity),
        .handleHealth = record("handleHealth", mc.Packet8UpdateHealth),
        .handleRespawn = record("handleRespawn", mc.Packet9Respawn),
    };
};

/// The classes by packet id.
const classes = [_]type{
    mc.Packet0KeepAlive,        mc.Packet1Login,           mc.Packet2Handshake,     mc.Packet3Chat,
    mc.Packet4UpdateTime,       mc.Packet5PlayerInventory, mc.Packet6SpawnPosition, mc.Packet7UseEntity,
    mc.Packet8UpdateHealth,     mc.Packet9Respawn,         mc.Packet10Flying,       mc.Packet11PlayerPosition,
    mc.Packet12PlayerLook,      mc.Packet13PlayerLookMove, mc.Packet14BlockDig,     mc.Packet15Place,
    mc.Packet16BlockItemSwitch, mc.Packet17Sleep,          mc.Packet18Animation,    mc.Packet19EntityAction,
};

fn newPacket(gpa: std.mem.Allocator, id: i32) !*Packet {
    switch (@as(usize, @intCast(id))) {
        inline 0...classes.len - 1 => |i| return oop.cast(Packet, try classes[i].init(gpa)),
        else => unreachable,
    }
}

/// The fields below the Packet part, formatted like the Java side does.
fn dump(w: *std.Io.Writer, value: anytype) !void {
    const info = @typeInfo(@TypeOf(value.*)).@"struct";
    inline for (info.field_names, info.field_types) |name, F| {
        if (comptime std.mem.eql(u8, name, "base")) {
            if (F != Packet) try dump(w, &value.base);
            // Packet15Place.held: Java's one field is `item_stack` here.
        } else if (F != ?*const ItemStack) {
            const v = @field(value, name);
            if (F == f32) {
                try w.print("{d}", .{@as(i32, @bitCast(v))});
            } else if (F == f64) {
                try w.print("{d}", .{@as(i64, @bitCast(v))});
            } else if (F == bool) {
                try w.print("{d}", .{@intFromBool(v)});
            } else if (F == ?[]const u8) {
                if (v) |string| {
                    var it: java.string.Utf16Iterator = .{ .bytes = string };
                    while (it.next()) |unit| try w.print("{d},", .{unit});
                } else try w.writeAll("null");
            } else if (F == ?ItemStack) {
                if (v) |s| {
                    try w.print("{d},{d},{d}", .{ s.item_id, s.stack_size, s.getItemDamage() });
                } else try w.writeAll("null");
            } else try w.print("{d}", .{v});
            try w.writeByte(';');
        }
    }
}

fn dumpPacket(w: *std.Io.Writer, p: *Packet) !void {
    switch (@as(usize, @intCast(p.getPacketId()))) {
        inline 0...classes.len - 1 => |i| try dump(w, oop.cast(classes[i], p)),
        else => unreachable,
    }
}

fn expectBytes(r: *const fixture.Record, i: usize, actual: []const u8) !void {
    var buf: [1024]i8 = undefined;
    try std.testing.expectEqualSlices(i8, fixture.parseArray(i8, r.rets[i], &buf), @ptrCast(actual));
}

fn expectState(r: *const fixture.Record, at: usize, p: *Packet) !void {
    var fields: [2048]u8 = undefined;
    var fw: std.Io.Writer = .fixed(&fields);
    try dumpPacket(&fw, p);
    try std.testing.expectEqualStrings(r.ret([]const u8, at), fw.buffered());
    var bytes: [1024]u8 = undefined;
    var w: std.Io.Writer = .fixed(&bytes);
    try Packet.writePacket(p, &w);
    try expectBytes(r, at + 1, w.buffered());
    try r.expect(i32, at + 2, p.getPacketSize());
    var handler: Handler = .{};
    p.processPacket(.{ .ptr = &handler, .vtable = &Handler.vtable });
    try std.testing.expectEqualStrings(r.ret([]const u8, at + 3), handler.called);
}

/// The WTF-8 form of the UTF-16 units of argument `i`.
fn text(gpa: std.mem.Allocator, r: *const fixture.Record, i: usize) ![]u8 {
    var units: [256]i32 = undefined;
    const u = fixture.parseArray(i32, r.args[i], &units);
    var bytes: [600]u8 = undefined;
    var w: std.Io.Writer = .fixed(&bytes);
    try w.writeInt(i16, @intCast(u.len), .big);
    for (u) |unit| try w.writeInt(u16, @intCast(unit), .big);
    var in: std.Io.Reader = .fixed(w.buffered());
    return Packet.readString(gpa, &in, std.math.maxInt(i16));
}

fn construct(gpa: std.mem.Allocator, r: *const fixture.Record, entity: *mc.Entity) !?*Packet {
    if (r.is("new")) return try newPacket(gpa, r.arg(i32, 0));
    if (r.is("flying")) return &(try mc.Packet10Flying.initOnGround(gpa, r.arg(bool, 0))).base;
    if (r.is("position")) return &(try mc.Packet11PlayerPosition.initPosition(gpa, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f64, 3), r.arg(bool, 4))).base.base;
    if (r.is("look")) return &(try mc.Packet12PlayerLook.initLook(gpa, r.arg(f32, 0), r.arg(f32, 1), r.arg(bool, 2))).base.base;
    if (r.is("lookMove")) return &(try mc.Packet13PlayerLookMove.initPositionLook(gpa, r.arg(f64, 0), r.arg(f64, 1), r.arg(f64, 2), r.arg(f64, 3), r.arg(f32, 4), r.arg(f32, 5), r.arg(bool, 6))).base.base;
    if (r.is("dig")) return &(try mc.Packet14BlockDig.initDig(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4))).base;
    if (r.is("place")) {
        const stack: ?ItemStack = if (r.arg(bool, 4)) ItemStack.init(r.arg(i32, 5), r.arg(i32, 6), r.arg(i32, 7)) else null;
        return &(try mc.Packet15Place.initPlace(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), stack)).base;
    }
    if (r.is("switch")) return &(try mc.Packet16BlockItemSwitch.initId(gpa, r.arg(i32, 0))).base;
    if (r.is("animation")) {
        entity.entity_id = r.arg(i32, 0);
        return &(try mc.Packet18Animation.initAnimation(gpa, entity, r.arg(i32, 1))).base;
    }
    if (r.is("action")) {
        entity.entity_id = r.arg(i32, 0);
        return &(try mc.Packet19EntityAction.initAction(gpa, entity, r.arg(i32, 1))).base;
    }
    if (r.is("use")) return &(try mc.Packet7UseEntity.initUse(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2))).base;
    if (r.is("respawn")) return &(try mc.Packet9Respawn.initDimension(gpa, @intCast(r.arg(i32, 0)))).base;
    if (r.is("login")) {
        const name = try text(gpa, r, 0);
        defer gpa.free(name);
        return &(try mc.Packet1Login.initClient(gpa, name, r.arg(i32, 1))).base;
    }
    if (r.is("handshake")) {
        const name = try text(gpa, r, 0);
        defer gpa.free(name);
        return &(try mc.Packet2Handshake.initUsername(gpa, name)).base;
    }
    if (r.is("chat")) {
        const message = try text(gpa, r, 0);
        defer gpa.free(message);
        return &(try mc.Packet3Chat.initMessage(gpa, message)).base;
    }
    return null;
}

test "packets 0 to 19 read, write and dispatch as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var counter: mc.PacketCounter = .init();
    var entity: mc.Entity = .{};

    var it = fixture.iter(@embedFile("fixtures/Packets0.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("read")) {
            const p = try newPacket(gpa, r.arg(i32, 0));
            defer p.release();
            var buf: [1024]i8 = undefined;
            var in: std.Io.Reader = .fixed(@ptrCast(fixture.parseArray(i8, r.args[1], &buf)));
            var status: i32 = 0;
            p.vtable.readPacketData(p, &in) catch |e| {
                status = if (e == error.EndOfStream) 1 else 2;
            };
            try r.expect(i32, 0, status);
            if (status != 0) continue;
            try r.expect(i32, 1, @intCast(in.bufferedLen()));
            try expectState(r, 2, p);
        } else if (r.is("addPacket")) {
            counter.addPacket(r.arg(i32, 0));
            try r.expect(i32, 0, counter.total_packets);
            try r.expect(i64, 1, counter.total_bytes);
        } else if (try construct(gpa, r, &entity)) |p| {
            defer p.release();
            try expectState(r, 0, p);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}

test "the server's packet constructors" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var entity: mc.Entity = .{};

    var it = fixture.iter(@embedFile("fixtures/Packets0.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        const p: *Packet = if (r.is("sleep")) blk: {
            entity.entity_id = r.arg(i32, 0);
            break :blk &(try mc.Packet17Sleep.initSleep(gpa, &entity, r.arg(i32, 1), r.arg(i32, 2), r.arg(i32, 3), r.arg(i32, 4))).base;
        } else if (r.is("loginServer"))
            &(try mc.Packet1Login.initServer(gpa, "Steve\u{a7}", r.arg(i32, 0), r.arg(i64, 1), @intCast(r.arg(i32, 2)))).base
        else if (r.is("time"))
            &(try mc.Packet4UpdateTime.initTime(gpa, r.arg(i64, 0))).base
        else if (r.is("inventory")) blk: {
            const stack: ItemStack = .init(r.arg(i32, 3), r.arg(i32, 4), r.arg(i32, 5));
            break :blk &(try mc.Packet5PlayerInventory.initItem(gpa, r.arg(i32, 0), r.arg(i32, 1), if (r.arg(bool, 2)) &stack else null)).base;
        } else if (r.is("spawn"))
            &(try mc.Packet6SpawnPosition.initPosition(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2))).base
        else if (r.is("health"))
            &(try mc.Packet8UpdateHealth.initHealth(gpa, r.arg(i32, 0))).base
        else {
            try cov.skip(gpa, &rec);
            continue;
        };
        defer p.release();
        var bytes: [256]u8 = undefined;
        var w: std.Io.Writer = .fixed(&bytes);
        try Packet.writePacket(p, &w);
        try expectBytes(r, 0, w.buffered());
        try r.expect(i32, 1, p.getPacketSize());
    }
    try cov.finish();
}
