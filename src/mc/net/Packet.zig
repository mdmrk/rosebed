const std = @import("std");

const java = @import("java");
const oop = java.oop;

const NetHandler = @import("NetHandler.zig");
const PacketCounter = @import("PacketCounter.zig");

const Packet = @This();

vtable: *const VTable,
creation_time_millis: i64,
is_chunk_data_packet: bool = false,
// Java shares one instance between connections and leaves it to the GC.
refs: std.atomic.Value(u32) = .init(1),
gpa: std.mem.Allocator = std.heap.smp_allocator,

pub const VTable = struct {
    getPacketId: *const fn (self: *Packet) i32,
    getPacketSize: *const fn (self: *Packet) i32,
    writePacketData: *const fn (self: *Packet, w: *std.Io.Writer) anyerror!void,
    processPacket: *const fn (self: *Packet, handler: NetHandler) void,
    destroy: *const fn (self: *Packet) void,
    readPacketData: *const fn (self: *Packet, r: *std.Io.Reader) anyerror!void,
};

/// java: Packet.<init>()V
/// Allocates a subclass `T` of Packet and fills in its Packet part; the other fields are `value`'s.
pub fn create(comptime T: type, gpa: std.mem.Allocator, value: T) std.mem.Allocator.Error!*T {
    const self = try gpa.create(T);
    self.* = value;
    const io = std.Io.Threaded.global_single_threaded.io();
    oop.cast(Packet, self).* = .{
        .vtable = vtableOf(T),
        .gpa = gpa,
        .creation_time_millis = @intCast(@divFloor(std.Io.Clock.now(.real, io).nanoseconds, std.time.ns_per_ms)),
    };
    return self;
}

fn vtableOf(comptime T: type) *const VTable {
    const adapter = struct {
        fn id(_: *Packet) i32 {
            return T.packet_id;
        }
        fn size(p: *Packet) i32 {
            const D = oop.Declaring(T, "getPacketSize");
            return D.getPacketSize(oop.cast(D, oop.cast(T, p)));
        }
        fn write(p: *Packet, w: *std.Io.Writer) anyerror!void {
            const D = oop.Declaring(T, "writePacketData");
            return D.writePacketData(oop.cast(D, oop.cast(T, p)), w);
        }
        fn read(p: *Packet, r: *std.Io.Reader) anyerror!void {
            const D = oop.Declaring(T, "readPacketData");
            return D.readPacketData(oop.cast(D, oop.cast(T, p)), r);
        }
        fn process(p: *Packet, handler: NetHandler) void {
            const D = oop.Declaring(T, "processPacket");
            D.processPacket(oop.cast(D, oop.cast(T, p)), handler);
        }
        fn free(p: *Packet) void {
            const self = oop.cast(T, p);
            const gpa = p.gpa;
            if (@hasDecl(T, "deinit")) self.deinit(gpa);
            gpa.destroy(self);
        }
        const vtable: VTable = .{
            .getPacketId = id,
            .getPacketSize = size,
            .writePacketData = write,
            .readPacketData = read,
            .processPacket = process,
            .destroy = free,
        };
    };
    return &adapter.vtable;
}

/// The parts of java.io.DataInputStream and DataOutputStream the packets need beyond `std.Io`.
pub const stream = struct {
    /// InputStream.read: -1 at the end of the stream instead of an error.
    pub fn read(r: *std.Io.Reader) !i32 {
        return r.takeByte() catch |e| if (e == error.EndOfStream) -1 else e;
    }

    pub fn write(w: *std.Io.Writer, v: i32) !void {
        try w.writeByte(@truncate(@as(u32, @bitCast(v))));
    }

    pub fn writeShort(w: *std.Io.Writer, v: i32) !void {
        try w.writeInt(i16, java.int.i2s(v), .big);
    }

    // DataOutputStream collapses every NaN to the canonical one.
    pub fn writeFloat(w: *std.Io.Writer, v: f32) !void {
        try w.writeInt(u32, if (std.math.isNan(v)) 0x7fc00000 else @bitCast(v), .big);
    }

    pub fn writeDouble(w: *std.Io.Writer, v: f64) !void {
        try w.writeInt(u64, if (std.math.isNan(v)) 0x7ff8000000000000 else @bitCast(v), .big);
    }

    pub fn readFloat(r: *std.Io.Reader) !f32 {
        return @bitCast(try r.takeInt(u32, .big));
    }

    pub fn readDouble(r: *std.Io.Reader) !f64 {
        return @bitCast(try r.takeInt(u64, .big));
    }
};

/// One entry of the two class maps of Java.
pub const Class = struct {
    name: []const u8,
    new: ?*const fn (gpa: std.mem.Allocator) std.mem.Allocator.Error!*Packet = null,
};

pub const Mappings = struct {
    id_to_class: [256]?Class = @splat(null),
    client_ids: [256]bool = @splat(false),
    server_ids: [256]bool = @splat(false),
};

/// java: Packet.addIdClassMapping(IZZLjava/lang/Class;)V
pub fn addIdClassMapping(m: *Mappings, id: i32, client: bool, server: bool, class: Class) error{ DuplicatePacketId, DuplicatePacketClass }!void {
    const i: usize = @intCast(id);
    if (m.id_to_class[i] != null) return error.DuplicatePacketId;
    for (m.id_to_class) |other| {
        if (other) |o| if (std.mem.eql(u8, o.name, class.name)) return error.DuplicatePacketClass;
    }
    m.id_to_class[i] = class;
    if (client) m.client_ids[i] = true;
    if (server) m.server_ids[i] = true;
}

fn classOf(comptime id: i32, comptime T: type, comptime name: []const u8) Class {
    comptime std.debug.assert(T.packet_id == id);
    const adapter = struct {
        fn new(gpa: std.mem.Allocator) std.mem.Allocator.Error!*Packet {
            return oop.cast(Packet, try T.init(gpa));
        }
    };
    return .{ .name = name, .new = adapter.new };
}

/// java: Packet.<clinit>()V
fn clinit() !Mappings {
    @setEvalBranchQuota(100_000);
    var m: Mappings = .{};
    try addIdClassMapping(&m, 0, true, true, classOf(0, @import("Packet0KeepAlive.zig"), "Packet0KeepAlive"));
    try addIdClassMapping(&m, 1, true, true, classOf(1, @import("Packet1Login.zig"), "Packet1Login"));
    try addIdClassMapping(&m, 2, true, true, classOf(2, @import("Packet2Handshake.zig"), "Packet2Handshake"));
    try addIdClassMapping(&m, 3, true, true, classOf(3, @import("Packet3Chat.zig"), "Packet3Chat"));
    try addIdClassMapping(&m, 4, true, false, classOf(4, @import("Packet4UpdateTime.zig"), "Packet4UpdateTime"));
    try addIdClassMapping(&m, 5, true, false, classOf(5, @import("Packet5PlayerInventory.zig"), "Packet5PlayerInventory"));
    try addIdClassMapping(&m, 6, true, false, classOf(6, @import("Packet6SpawnPosition.zig"), "Packet6SpawnPosition"));
    try addIdClassMapping(&m, 7, false, true, classOf(7, @import("Packet7UseEntity.zig"), "Packet7UseEntity"));
    try addIdClassMapping(&m, 8, true, false, classOf(8, @import("Packet8UpdateHealth.zig"), "Packet8UpdateHealth"));
    try addIdClassMapping(&m, 9, true, true, classOf(9, @import("Packet9Respawn.zig"), "Packet9Respawn"));
    try addIdClassMapping(&m, 10, true, true, classOf(10, @import("Packet10Flying.zig"), "Packet10Flying"));
    try addIdClassMapping(&m, 11, true, true, classOf(11, @import("Packet11PlayerPosition.zig"), "Packet11PlayerPosition"));
    try addIdClassMapping(&m, 12, true, true, classOf(12, @import("Packet12PlayerLook.zig"), "Packet12PlayerLook"));
    try addIdClassMapping(&m, 13, true, true, classOf(13, @import("Packet13PlayerLookMove.zig"), "Packet13PlayerLookMove"));
    try addIdClassMapping(&m, 14, false, true, classOf(14, @import("Packet14BlockDig.zig"), "Packet14BlockDig"));
    try addIdClassMapping(&m, 15, false, true, classOf(15, @import("Packet15Place.zig"), "Packet15Place"));
    try addIdClassMapping(&m, 16, false, true, classOf(16, @import("Packet16BlockItemSwitch.zig"), "Packet16BlockItemSwitch"));
    try addIdClassMapping(&m, 17, true, false, classOf(17, @import("Packet17Sleep.zig"), "Packet17Sleep"));
    try addIdClassMapping(&m, 18, true, true, classOf(18, @import("Packet18Animation.zig"), "Packet18Animation"));
    try addIdClassMapping(&m, 19, false, true, classOf(19, @import("Packet19EntityAction.zig"), "Packet19EntityAction"));
    try addIdClassMapping(&m, 20, true, false, classOf(20, @import("Packet20NamedEntitySpawn.zig"), "Packet20NamedEntitySpawn"));
    try addIdClassMapping(&m, 21, true, false, classOf(21, @import("Packet21PickupSpawn.zig"), "Packet21PickupSpawn"));
    try addIdClassMapping(&m, 22, true, false, classOf(22, @import("Packet22Collect.zig"), "Packet22Collect"));
    try addIdClassMapping(&m, 23, true, false, classOf(23, @import("Packet23VehicleSpawn.zig"), "Packet23VehicleSpawn"));
    try addIdClassMapping(&m, 24, true, false, classOf(24, @import("Packet24MobSpawn.zig"), "Packet24MobSpawn"));
    try addIdClassMapping(&m, 25, true, false, classOf(25, @import("Packet25EntityPainting.zig"), "Packet25EntityPainting"));
    try addIdClassMapping(&m, 27, false, true, classOf(27, @import("Packet27Position.zig"), "Packet27Position"));
    try addIdClassMapping(&m, 28, true, false, classOf(28, @import("Packet28EntityVelocity.zig"), "Packet28EntityVelocity"));
    try addIdClassMapping(&m, 29, true, false, classOf(29, @import("Packet29DestroyEntity.zig"), "Packet29DestroyEntity"));
    try addIdClassMapping(&m, 30, true, false, classOf(30, @import("Packet30Entity.zig"), "Packet30Entity"));
    try addIdClassMapping(&m, 31, true, false, classOf(31, @import("Packet31RelEntityMove.zig"), "Packet31RelEntityMove"));
    try addIdClassMapping(&m, 32, true, false, classOf(32, @import("Packet32EntityLook.zig"), "Packet32EntityLook"));
    try addIdClassMapping(&m, 33, true, false, classOf(33, @import("Packet33RelEntityMoveLook.zig"), "Packet33RelEntityMoveLook"));
    try addIdClassMapping(&m, 34, true, false, classOf(34, @import("Packet34EntityTeleport.zig"), "Packet34EntityTeleport"));
    try addIdClassMapping(&m, 38, true, false, classOf(38, @import("Packet38EntityStatus.zig"), "Packet38EntityStatus"));
    try addIdClassMapping(&m, 39, true, false, classOf(39, @import("Packet39AttachEntity.zig"), "Packet39AttachEntity"));
    try addIdClassMapping(&m, 40, true, false, classOf(40, @import("Packet40EntityMetadata.zig"), "Packet40EntityMetadata"));
    try addIdClassMapping(&m, 50, true, false, classOf(50, @import("Packet50PreChunk.zig"), "Packet50PreChunk"));
    try addIdClassMapping(&m, 51, true, false, classOf(51, @import("Packet51MapChunk.zig"), "Packet51MapChunk"));
    try addIdClassMapping(&m, 52, true, false, classOf(52, @import("Packet52MultiBlockChange.zig"), "Packet52MultiBlockChange"));
    try addIdClassMapping(&m, 53, true, false, classOf(53, @import("Packet53BlockChange.zig"), "Packet53BlockChange"));
    try addIdClassMapping(&m, 54, true, false, classOf(54, @import("Packet54PlayNoteBlock.zig"), "Packet54PlayNoteBlock"));
    try addIdClassMapping(&m, 60, true, false, classOf(60, @import("Packet60Explosion.zig"), "Packet60Explosion"));
    try addIdClassMapping(&m, 61, true, false, classOf(61, @import("Packet61DoorChange.zig"), "Packet61DoorChange"));
    try addIdClassMapping(&m, 70, true, false, classOf(70, @import("Packet70Bed.zig"), "Packet70Bed"));
    try addIdClassMapping(&m, 71, true, false, classOf(71, @import("Packet71Weather.zig"), "Packet71Weather"));
    try addIdClassMapping(&m, 100, true, false, classOf(100, @import("Packet100OpenWindow.zig"), "Packet100OpenWindow"));
    try addIdClassMapping(&m, 101, true, true, classOf(101, @import("Packet101CloseWindow.zig"), "Packet101CloseWindow"));
    try addIdClassMapping(&m, 102, false, true, classOf(102, @import("Packet102WindowClick.zig"), "Packet102WindowClick"));
    try addIdClassMapping(&m, 103, true, false, classOf(103, @import("Packet103SetSlot.zig"), "Packet103SetSlot"));
    try addIdClassMapping(&m, 104, true, false, classOf(104, @import("Packet104WindowItems.zig"), "Packet104WindowItems"));
    try addIdClassMapping(&m, 105, true, false, classOf(105, @import("Packet105UpdateProgressbar.zig"), "Packet105UpdateProgressbar"));
    try addIdClassMapping(&m, 106, true, true, classOf(106, @import("Packet106Transaction.zig"), "Packet106Transaction"));
    try addIdClassMapping(&m, 130, true, true, classOf(130, @import("Packet130UpdateSign.zig"), "Packet130UpdateSign"));
    try addIdClassMapping(&m, 131, true, false, classOf(131, @import("Packet131MapData.zig"), "Packet131MapData"));
    try addIdClassMapping(&m, 200, true, false, classOf(200, @import("Packet200Statistic.zig"), "Packet200Statistic"));
    try addIdClassMapping(&m, 255, true, true, classOf(255, @import("Packet255KickDisconnect.zig"), "Packet255KickDisconnect"));
    return m;
}

pub const mappings: Mappings = clinit() catch |e| @compileError(@errorName(e));

pub var packet_stats: [256]?PacketCounter = @splat(null);
pub var total_packets_count: i32 = 0;
// Every connection's read thread counts into these.
var stats_lock: std.atomic.Mutex = .unlocked;

/// java: Packet.getNewPacket(I)LPacket;
pub fn getNewPacket(gpa: std.mem.Allocator, id: i32) !?*Packet {
    const class = mappings.id_to_class[std.math.cast(u8, id) orelse return null] orelse return null;
    const new = class.new orelse return error.PacketNotPorted;
    return try new(gpa);
}

/// java: Packet.getPacketId()I
pub fn getPacketId(self: *Packet) i32 {
    return self.vtable.getPacketId(self);
}

/// java: Packet.readPacket(Ljava/io/DataInputStream;Z)LPacket;
pub fn readPacket(gpa: std.mem.Allocator, r: *std.Io.Reader, is_server: bool) !?*Packet {
    const id = try stream.read(r);
    if (id == -1) return null;
    const i: usize = @intCast(id);
    if (is_server and !mappings.server_ids[i] or !is_server and !mappings.client_ids[i]) return error.BadPacketId;
    const packet = try getNewPacket(gpa, id) orelse return error.BadPacketId;
    errdefer packet.release();
    packet.readPacketData(r) catch |e| {
        if (e != error.EndOfStream) return e;
        std.log.info("Reached end of stream", .{});
        packet.release();
        return null;
    };
    while (!stats_lock.tryLock()) std.atomic.spinLoopHint();
    defer stats_lock.unlock();
    if (packet_stats[i] == null) packet_stats[i] = .init();
    packet_stats[i].?.addPacket(packet.getPacketSize());
    total_packets_count +%= 1;
    return packet;
}

/// java: Packet.writePacket(LPacket;Ljava/io/DataOutputStream;)V
pub fn writePacket(packet: *Packet, w: *std.Io.Writer) anyerror!void {
    try stream.write(w, packet.getPacketId());
    try packet.writePacketData(w);
}

/// java: Packet.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet, r: *std.Io.Reader) anyerror!void {
    return self.vtable.readPacketData(self, r);
}

/// java: Packet.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet, w: *std.Io.Writer) anyerror!void {
    return self.vtable.writePacketData(self, w);
}

/// java: Packet.getPacketSize()I
pub fn getPacketSize(self: *Packet) i32 {
    return self.vtable.getPacketSize(self);
}

/// java: Packet.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet, handler: NetHandler) void {
    self.vtable.processPacket(self, handler);
}

pub fn retain(self: *Packet) void {
    _ = self.refs.fetchAdd(1, .monotonic);
}

pub fn release(self: *Packet) void {
    if (self.refs.fetchSub(1, .acq_rel) == 1) self.vtable.destroy(self);
}

/// java: Packet.writeString(Ljava/lang/String;Ljava/io/DataOutputStream;)V
pub fn writeString(text: []const u8, w: *std.Io.Writer) !void {
    if (java.string.length(text) > std.math.maxInt(i16)) return error.StringTooBig;
    try w.writeInt(i16, @intCast(java.string.length(text)), .big);
    var it: java.string.Utf16Iterator = .{ .bytes = text };
    while (it.next()) |unit| try w.writeInt(u16, unit, .big);
}

/// java: Packet.readString(Ljava/io/DataInputStream;I)Ljava/lang/String;
pub fn readString(gpa: std.mem.Allocator, r: *std.Io.Reader, max_length: i32) ![]u8 {
    const length = try r.takeInt(i16, .big);
    if (length > max_length) return error.StringTooLong;
    if (length < 0) return error.NegativeLength;
    var text: std.ArrayList(u8) = .empty;
    errdefer text.deinit(gpa);
    var pending_high: ?u16 = null;
    for (0..@intCast(length)) |_| {
        const unit = try r.takeInt(u16, .big);
        if (pending_high) |high| {
            pending_high = null;
            if (std.unicode.utf16IsLowSurrogate(unit)) {
                const cp = 0x10000 + ((@as(u21, high) - 0xD800) << 10) + (unit - 0xDC00);
                try appendCodepoint(gpa, &text, cp);
                continue;
            }
            try appendCodepoint(gpa, &text, high);
        }
        if (std.unicode.utf16IsHighSurrogate(unit)) {
            pending_high = unit;
        } else {
            try appendCodepoint(gpa, &text, unit);
        }
    }
    if (pending_high) |high| try appendCodepoint(gpa, &text, high);
    return text.toOwnedSlice(gpa);
}

// Lone surrogates are kept as WTF-8 so no char is lost on the way in.
fn appendCodepoint(gpa: std.mem.Allocator, text: *std.ArrayList(u8), cp: u21) !void {
    var buf: [4]u8 = undefined;
    const n: usize = if (cp < 0x80) 1 else if (cp < 0x800) 2 else if (cp < 0x10000) 3 else 4;
    switch (n) {
        1 => buf[0] = @intCast(cp),
        2 => {
            buf[0] = @intCast(0xC0 | (cp >> 6));
            buf[1] = @intCast(0x80 | (cp & 0x3F));
        },
        3 => {
            buf[0] = @intCast(0xE0 | (cp >> 12));
            buf[1] = @intCast(0x80 | ((cp >> 6) & 0x3F));
            buf[2] = @intCast(0x80 | (cp & 0x3F));
        },
        else => {
            buf[0] = @intCast(0xF0 | (cp >> 18));
            buf[1] = @intCast(0x80 | ((cp >> 12) & 0x3F));
            buf[2] = @intCast(0x80 | ((cp >> 6) & 0x3F));
            buf[3] = @intCast(0x80 | (cp & 0x3F));
        },
    }
    try text.appendSlice(gpa, buf[0..n]);
}
