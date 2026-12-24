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
        .handleOpenWindow = record("handleOpenWindow", mc.Packet100OpenWindow),
        .handleCloseWindow = record("handleCloseWindow", mc.Packet101CloseWindow),
        .handleWindowClick = record("handleWindowClick", mc.Packet102WindowClick),
        .handleSetSlot = record("handleSetSlot", mc.Packet103SetSlot),
        .handleWindowItems = record("handleWindowItems", mc.Packet104WindowItems),
        .handleUpdateProgressbar = record("handleUpdateProgressbar", mc.Packet105UpdateProgressbar),
        .handleTransaction = record("handleTransaction", mc.Packet106Transaction),
        .handleSignUpdate = record("handleSignUpdate", mc.Packet130UpdateSign),
        .handleMapData = record("handleMapData", mc.Packet131MapData),
        .handleStatistic = record("handleStatistic", mc.Packet200Statistic),
        .handleKickDisconnect = record("handleKickDisconnect", mc.Packet255KickDisconnect),
    };
};

const classes = .{
    mc.Packet100OpenWindow,  mc.Packet101CloseWindow,    mc.Packet102WindowClick,
    mc.Packet103SetSlot,     mc.Packet104WindowItems,    mc.Packet105UpdateProgressbar,
    mc.Packet106Transaction, mc.Packet130UpdateSign,     mc.Packet131MapData,
    mc.Packet200Statistic,   mc.Packet255KickDisconnect,
};

fn dumpString(w: *std.Io.Writer, text: ?[]const u8) !void {
    var it: java.string.Utf16Iterator = .{ .bytes = text orelse return w.writeAll("null") };
    while (it.next()) |unit| try w.print("{d},", .{unit});
}

fn dumpStack(w: *std.Io.Writer, maybe: ?ItemStack) !void {
    const s = maybe orelse return w.writeAll("null");
    try w.print("{d},{d},{d}", .{ s.item_id, s.stack_size, s.getItemDamage() });
}

fn dumpField(w: *std.Io.Writer, comptime name: []const u8, value: anytype) !void {
    const F = @TypeOf(value);
    if (F == bool) {
        try w.print("{d}", .{@intFromBool(value)});
    } else if (F == i32 or F == i16) {
        try w.print("{d}", .{value});
    } else if (F == ?ItemStack) {
        try dumpStack(w, value);
    } else if (F == ?[]?ItemStack) {
        if (value) |stacks| {
            try w.print("{d}:", .{stacks.len});
            for (stacks) |s| {
                try dumpStack(w, s);
                try w.writeByte('|');
            }
        } else try w.writeAll("null");
    } else if (F == ?[4]?[]const u8) {
        if (value) |lines| {
            try w.writeAll("4:");
            for (lines) |line| {
                try dumpString(w, line);
                try w.writeByte('|');
            }
        } else try w.writeAll("null");
    } else if (comptime std.mem.eql(u8, name, "data")) {
        if (value) |data| {
            var h: i32 = 0;
            for (data) |v| h = h *% 31 +% @as(i8, @bitCast(v));
            try w.print("{d}:{d}", .{ data.len, h });
        } else try w.writeAll("null");
    } else {
        try dumpString(w, value);
    }
    try w.writeByte(';');
}

fn dumpPacket(w: *std.Io.Writer, p: *Packet) !void {
    try w.print("{d};", .{@intFromBool(p.is_chunk_data_packet)});
    inline for (classes) |T| {
        if (T.packet_id == p.getPacketId()) {
            const value = oop.cast(T, p);
            inline for (@typeInfo(T).@"struct".field_names) |name| {
                if (comptime !std.mem.eql(u8, name, "base")) try dumpField(w, name, @field(value, name));
            }
            return;
        }
    }
    unreachable;
}

fn expectState(r: *const fixture.Record, at: usize, p: *Packet) !void {
    var fields: [8192]u8 = undefined;
    var fw: std.Io.Writer = .fixed(&fields);
    try dumpPacket(&fw, p);
    try std.testing.expectEqualStrings(r.ret([]const u8, at), fw.buffered());
    var bytes: [4096]u8 = undefined;
    var w: std.Io.Writer = .fixed(&bytes);
    var written: []const u8 = "";
    if (Packet.writePacket(p, &w)) {
        written = w.buffered();
    } else |e| try std.testing.expectEqual(error.NullPointer, e);
    try r.expectHashBytes(at + 1, written);
    // -1 is Java's NullPointerException.
    if (r.ret(i32, at + 2) != -1) try r.expect(i32, at + 2, p.getPacketSize());
    var handler: Handler = .{};
    p.processPacket(.{ .ptr = &handler, .vtable = &Handler.vtable });
    try std.testing.expectEqualStrings(r.ret([]const u8, at + 3), handler.called);
}

/// The WTF-8 form of the UTF-16 units in argument `i`.
fn string(gpa: std.mem.Allocator, r: *const fixture.Record, i: usize) ![]u8 {
    var units: [128]i32 = undefined;
    const all = fixture.parseArray(i32, r.args[i], &units);
    var bytes: [512]u8 = undefined;
    var w: std.Io.Writer = .fixed(&bytes);
    try w.writeInt(i16, @intCast(all.len), .big);
    for (all) |unit| try w.writeInt(u16, @intCast(unit), .big);
    var in: std.Io.Reader = .fixed(w.buffered());
    return Packet.readString(gpa, &in, std.math.maxInt(i16));
}

fn expectNew(r: *const fixture.Record, p: *Packet) !void {
    defer p.release();
    try expectState(r, 0, p);
}

test "packets 100 to 255 read, write and dispatch as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/Packets3.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("new")) {
            try expectNew(r, (try Packet.getNewPacket(gpa, r.arg(i32, 0))).?);
        } else if (r.is("read")) {
            const p = (try Packet.getNewPacket(gpa, r.arg(i32, 0))).?;
            defer p.release();
            var buf: [1024]i8 = undefined;
            var in: std.Io.Reader = .fixed(@ptrCast(fixture.parseArray(i8, r.args[1], &buf)));
            var status: i32 = 0;
            p.readPacketData(&in) catch |e| {
                status = switch (e) {
                    error.EndOfStream => 1,
                    error.NegativeArraySize => 3,
                    else => 2,
                };
            };
            try r.expect(i32, 0, status);
            if (status != 0) continue;
            try r.expect(i32, 1, @intCast(in.bufferedLen()));
            try expectState(r, 2, p);
        } else if (r.is("close")) {
            try expectNew(r, &(try mc.Packet101CloseWindow.initWindow(gpa, r.arg(i32, 0))).base);
        } else if (r.is("transaction")) {
            try expectNew(r, &(try mc.Packet106Transaction.initTransaction(gpa, r.arg(i32, 0), @intCast(r.arg(i32, 1)), r.arg(bool, 2))).base);
        } else if (r.is("click")) {
            const held: ?ItemStack = if (r.arg(bool, 4)) .init(r.arg(i32, 5), r.arg(i32, 6), r.arg(i32, 7)) else null;
            try expectNew(r, &(try mc.Packet102WindowClick.initClick(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), r.arg(bool, 3), held, @intCast(r.arg(i32, 8)))).base);
        } else if (r.is("sign")) {
            var lines: [4][]u8 = undefined;
            for (&lines, 3..) |*line, i| line.* = try string(gpa, r, i);
            defer for (lines) |line| gpa.free(line);
            try expectNew(r, &(try mc.Packet130UpdateSign.initSign(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2), .{ lines[0], lines[1], lines[2], lines[3] })).base);
        } else if (r.is("kick")) {
            const reason = try string(gpa, r, 0);
            defer gpa.free(reason);
            try expectNew(r, &(try mc.Packet255KickDisconnect.initReason(gpa, reason)).base);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}

fn expectPacket(r: *const fixture.Record, p: *Packet) !void {
    defer p.release();
    var bytes: [4096]u8 = undefined;
    var w: std.Io.Writer = .fixed(&bytes);
    try Packet.writePacket(p, &w);
    try r.expectHashBytes(0, w.buffered());
    try r.expect(i32, 1, p.getPacketSize());
    try r.expect(bool, 2, p.is_chunk_data_packet);
}

fn stackOf(t: []const i32) ?ItemStack {
    return if (t[0] < 0) null else .init(t[0], t[1], t[2]);
}

test "the server's window, statistic and map packet constructors" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);

    var it = fixture.iter(@embedFile("fixtures/Packets3.server.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("window")) {
            const title = try string(gpa, r, 2);
            defer gpa.free(title);
            try expectPacket(r, &(try mc.Packet100OpenWindow.initWindow(gpa, r.arg(i32, 0), r.arg(i32, 1), title, r.arg(i32, 3))).base);
        } else if (r.is("slot")) {
            var t: [3]i32 = undefined;
            var held = stackOf(fixture.parseArray(i32, r.args[2], &t));
            const p = try mc.Packet103SetSlot.initSlot(gpa, r.arg(i32, 0), r.arg(i32, 1), if (held) |*s| s else null);
            if (held) |*s| s.stack_size +%= 1;
            try expectPacket(r, &p.base);
        } else if (r.is("items")) {
            var ints: [192]i32 = undefined;
            const all = fixture.parseArray(i32, r.args[1], &ints);
            var stacks: [64]?ItemStack = undefined;
            var list: [64]?*const ItemStack = undefined;
            const n = all.len / 3;
            for (0..n) |i| {
                stacks[i] = stackOf(all[i * 3 ..][0..3]);
                list[i] = if (stacks[i]) |*s| s else null;
            }
            const p = try mc.Packet104WindowItems.initItems(gpa, r.arg(i32, 0), list[0..n]);
            for (stacks[0..n]) |*maybe| if (maybe.*) |*s| {
                s.stack_size +%= 1;
            };
            try expectPacket(r, &p.base);
        } else if (r.is("progress")) {
            try expectPacket(r, &(try mc.Packet105UpdateProgressbar.initProgress(gpa, r.arg(i32, 0), r.arg(i32, 1), r.arg(i32, 2))).base);
        } else if (r.is("statistic")) {
            try expectPacket(r, &(try mc.Packet200Statistic.initStatistic(gpa, r.arg(i32, 0), r.arg(i32, 1))).base);
        } else if (r.is("map")) {
            var buf: [512]i8 = undefined;
            const data = try gpa.dupe(u8, @ptrCast(fixture.parseArray(i8, r.args[2], &buf)));
            try expectPacket(r, &(try mc.Packet131MapData.initMap(gpa, @intCast(r.arg(i32, 0)), @intCast(r.arg(i32, 1)), data)).base);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
