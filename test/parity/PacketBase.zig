const std = @import("std");

const java = @import("java");
const mc = @import("mc");

const fixture = @import("fixture.zig");

const oop = java.oop;
const Packet = mc.NetworkManager.Packet;
const NetHandler = mc.NetworkManager.NetHandler;

/// Java name, Zig name and packet class of every handler.
const handlers = .{
    .{ "handleMapChunk", "handleMapChunk", NetHandler.Packet51MapChunk },
    .{ "handleKickDisconnect", "handleKickDisconnect", NetHandler.Packet255KickDisconnect },
    .{ "handleLogin", "handleLogin", mc.Packet1Login },
    .{ "handleFlying", "handleFlying", mc.Packet10Flying },
    .{ "handleMultiBlockChange", "handleMultiBlockChange", NetHandler.Packet52MultiBlockChange },
    .{ "handleBlockDig", "handleBlockDig", mc.Packet14BlockDig },
    .{ "handleBlockChange", "handleBlockChange", NetHandler.Packet53BlockChange },
    .{ "handlePreChunk", "handlePreChunk", NetHandler.Packet50PreChunk },
    .{ "handleNamedEntitySpawn", "handleNamedEntitySpawn", NetHandler.Packet20NamedEntitySpawn },
    .{ "handleEntity", "handleEntity", NetHandler.Packet30Entity },
    .{ "handleEntityTeleport", "handleEntityTeleport", NetHandler.Packet34EntityTeleport },
    .{ "handlePlace", "handlePlace", mc.Packet15Place },
    .{ "handleBlockItemSwitch", "handleBlockItemSwitch", mc.Packet16BlockItemSwitch },
    .{ "handleDestroyEntity", "handleDestroyEntity", NetHandler.Packet29DestroyEntity },
    .{ "handlePickupSpawn", "handlePickupSpawn", NetHandler.Packet21PickupSpawn },
    .{ "handleCollect", "handleCollect", NetHandler.Packet22Collect },
    .{ "handleChat", "handleChat", mc.Packet3Chat },
    .{ "handleVehicleSpawn", "handleVehicleSpawn", NetHandler.Packet23VehicleSpawn },
    .{ "handleArmAnimation", "handleArmAnimation", mc.Packet18Animation },
    .{ "func_21147_a", "handleEntityAction", mc.Packet19EntityAction },
    .{ "handleHandshake", "handleHandshake", mc.Packet2Handshake },
    .{ "handleMobSpawn", "handleMobSpawn", NetHandler.Packet24MobSpawn },
    .{ "handleUpdateTime", "handleUpdateTime", mc.Packet4UpdateTime },
    .{ "handleSpawnPosition", "handleSpawnPosition", mc.Packet6SpawnPosition },
    .{ "func_6498_a", "handleEntityVelocity", NetHandler.Packet28EntityVelocity },
    .{ "func_21148_a", "handleEntityMetadata", NetHandler.Packet40EntityMetadata },
    .{ "func_6497_a", "handleAttachEntity", NetHandler.Packet39AttachEntity },
    .{ "handleUseEntity", "handleUseEntity", mc.Packet7UseEntity },
    .{ "func_9447_a", "handleEntityStatus", NetHandler.Packet38EntityStatus },
    .{ "handleHealth", "handleHealth", mc.Packet8UpdateHealth },
    .{ "func_9448_a", "handleRespawn", mc.Packet9Respawn },
    .{ "func_12245_a", "handleExplosion", NetHandler.Packet60Explosion },
    .{ "func_20087_a", "handleOpenWindow", NetHandler.Packet100OpenWindow },
    .{ "func_20092_a", "handleCloseWindow", NetHandler.Packet101CloseWindow },
    .{ "func_20091_a", "handleWindowClick", NetHandler.Packet102WindowClick },
    .{ "func_20088_a", "handleSetSlot", NetHandler.Packet103SetSlot },
    .{ "func_20094_a", "handleWindowItems", NetHandler.Packet104WindowItems },
    .{ "handleSignUpdate", "handleSignUpdate", NetHandler.Packet130UpdateSign },
    .{ "func_20090_a", "handleUpdateProgressbar", NetHandler.Packet105UpdateProgressbar },
    .{ "handlePlayerInventory", "handlePlayerInventory", mc.Packet5PlayerInventory },
    .{ "func_20089_a", "handleTransaction", NetHandler.Packet106Transaction },
    .{ "func_21146_a", "handlePainting", NetHandler.Packet25EntityPainting },
    .{ "handleNotePlay", "handleNotePlay", NetHandler.Packet54PlayNoteBlock },
    .{ "func_27245_a", "handleStatistic", NetHandler.Packet200Statistic },
    .{ "func_22186_a", "handleSleep", mc.Packet17Sleep },
    .{ "func_22185_a", "handlePosition", NetHandler.Packet27Position },
    .{ "func_25118_a", "handleBed", NetHandler.Packet70Bed },
    .{ "handleWeather", "handleWeather", NetHandler.Packet71Weather },
    .{ "func_28116_a", "handleMapData", mc.Packet131MapData },
    .{ "func_28115_a", "handleDoorChange", NetHandler.Packet61DoorChange },
};

const Recorder = struct {
    registered: ?*Packet = null,

    fn isServerHandler(_: *anyopaque) bool {
        return false;
    }

    fn registerPacket(ptr: *anyopaque, packet: *Packet) void {
        const self: *Recorder = @ptrCast(@alignCast(ptr));
        self.registered = packet;
    }

    const vtable: NetHandler.VTable = .{ .isServerHandler = isServerHandler, .registerPacket = registerPacket };

    fn interface(self: *Recorder) NetHandler {
        return .{ .ptr = self, .vtable = &vtable };
    }
};

fn expectFlags(m: *const Packet.Mappings, r: *const fixture.Record, at: usize, id: usize) !void {
    try r.expect(bool, at, m.client_ids[id]);
    try r.expect(bool, at + 1, m.server_ids[id]);
}

/// The WTF-8 form of UTF-16 units.
fn string(gpa: std.mem.Allocator, units: []const i32) ![]u8 {
    var bytes: [256]u8 = undefined;
    var w: std.Io.Writer = .fixed(&bytes);
    try w.writeInt(i16, @intCast(units.len), .big);
    for (units) |unit| try w.writeInt(u16, @intCast(unit), .big);
    var r: std.Io.Reader = .fixed(w.buffered());
    return Packet.readString(gpa, &r, std.math.maxInt(i16));
}

fn status(e: anyerror) i32 {
    return if (e == error.EndOfStream) 1 else 2;
}

test "the packet registry, framing, strings and the base handler behave as in b1.7.3" {
    const gpa = std.testing.allocator;
    var cov: fixture.Coverage = .{};
    defer cov.deinit(gpa);
    var mappings = Packet.mappings;

    var it = fixture.iter(@embedFile("fixtures/PacketBase.tsv"));
    while (it.next()) |rec| {
        try cov.handled(gpa, &rec);
        const r = &rec;
        if (r.is("mapping")) {
            const id = r.arg(i32, 0);
            const i = std.math.cast(u8, id);
            const class = if (i) |at| Packet.mappings.id_to_class[at] else null;
            try std.testing.expectEqualStrings(r.ret([]const u8, 0), if (class) |c| c.name else "-");
            if (i) |at| try expectFlags(&Packet.mappings, r, 1, at);
            if (class == null) {
                try std.testing.expectEqual(null, try Packet.getNewPacket(gpa, id));
            } else if (class.?.new != null) {
                const p = (try Packet.getNewPacket(gpa, id)).?;
                defer p.release();
                try std.testing.expectEqual(id, p.getPacketId());
            }
        } else if (r.is("addIdClassMapping")) {
            const id = r.arg(i32, 0);
            const result: i32 = if (Packet.addIdClassMapping(&mappings, id, r.arg(bool, 1), r.arg(bool, 2), .{ .name = r.arg([]const u8, 3) })) 0 else |e| switch (e) {
                error.DuplicatePacketId => 1,
                error.DuplicatePacketClass => 2,
            };
            try r.expect(i32, 0, result);
            try expectFlags(&mappings, r, 1, @intCast(id));
        } else if (r.is("readPacket")) {
            var buf: [256]i8 = undefined;
            var in: std.Io.Reader = .fixed(@ptrCast(fixture.parseArray(i8, r.args[0], &buf)));
            const total = Packet.total_packets_count;
            var got: i32 = 1;
            var id: i32 = -1;
            var size: i32 = -1;
            // The counters are global and other tests read packets too.
            const counted: mc.PacketCounter = if (in.bufferedLen() == 0) .init() else Packet.packet_stats[in.buffered()[0]] orelse .init();
            if (Packet.readPacket(gpa, &in, r.arg(bool, 1))) |result| {
                if (result) |p| {
                    defer p.release();
                    got = 0;
                    id = p.getPacketId();
                    size = p.getPacketSize();
                }
            } else |e| {
                try std.testing.expect(e != error.PacketNotPorted);
                got = 2;
            }
            try r.expect(i32, 0, got);
            try r.expect(i32, 1, id);
            try r.expect(i32, 2, size);
            // How far a failed read got depends on the stream, and the connection is dropped.
            if (got == 0) try r.expect(i32, 3, @intCast(in.bufferedLen()));
            try r.expect(i32, 4, Packet.total_packets_count - total);
            if (got == 0) {
                const after = Packet.packet_stats[@intCast(id)].?;
                try r.expect(i64, 5, after.total_packets - counted.total_packets);
                try r.expect(i64, 6, after.total_bytes - counted.total_bytes);
            }
        } else if (r.is("writeString")) {
            var units: [64]i32 = undefined;
            const text = try string(gpa, fixture.parseArray(i32, r.args[0], &units));
            defer gpa.free(text);
            var bytes: [256]u8 = undefined;
            var w: std.Io.Writer = .fixed(&bytes);
            try Packet.writeString(text, &w);
            try r.expectHashBytes(0, w.buffered());
        } else if (r.is("writeLong")) {
            const text = try gpa.alloc(u8, @intCast(r.arg(i32, 0)));
            defer gpa.free(text);
            @memset(text, 'a');
            var out: std.Io.Writer.Allocating = .init(gpa);
            defer out.deinit();
            var result: i32 = 0;
            Packet.writeString(text, &out.writer) catch |e| {
                result = status(e);
            };
            try r.expect(i32, 0, result);
            try r.expectHashBytes(1, out.written());
        } else if (r.is("readString")) {
            var buf: [256]i8 = undefined;
            var in: std.Io.Reader = .fixed(@ptrCast(fixture.parseArray(i8, r.args[0], &buf)));
            if (Packet.readString(gpa, &in, r.arg(i32, 1))) |text| {
                defer gpa.free(text);
                try r.expect(i32, 0, 0);
                var units: java.string.Utf16Iterator = .{ .bytes = text };
                var expected: [128]i32 = undefined;
                for (fixture.parseArray(i32, r.rets[1], &expected)) |unit| try std.testing.expectEqual(unit, @as(i32, units.next().?));
                try std.testing.expectEqual(null, units.next());
                try r.expect(i32, 2, @intCast(in.bufferedLen()));
            } else |e| try r.expect(i32, 0, status(e));
        } else if (r.is("handler")) {
            var found = false;
            inline for (handlers) |h| {
                if (std.mem.eql(u8, r.arg([]const u8, 0), h[0])) {
                    found = true;
                    var packet: h[2] = undefined;
                    var recorder: Recorder = .{};
                    @field(NetHandler, h[1])(recorder.interface(), &packet);
                    const expected: ?*Packet = if (r.ret(bool, 0)) oop.cast(Packet, &packet) else null;
                    try std.testing.expectEqual(expected, recorder.registered);
                }
            }
            try std.testing.expect(found);
        } else if (r.is("handleErrorMessage")) {
            var recorder: Recorder = .{};
            recorder.interface().handleErrorMessage("disconnect.closed", &.{});
            try r.expect(bool, 0, recorder.registered != null);
        } else try cov.skip(gpa, &rec);
    }
    try cov.finish();
}
