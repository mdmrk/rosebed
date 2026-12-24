const std = @import("std");

const java = @import("java");
const oop = java.oop;

const NetHandler = @import("NetHandler.zig");

// TODO(port: packet-base): only the string helpers and what NetworkManager calls.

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
    readPacketData: *const fn (self: *Packet, r: *std.Io.Reader) anyerror!void = unread,
};

fn unread(_: *Packet, _: *std.Io.Reader) anyerror!void {
    return error.PacketsNotPorted;
}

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

pub var read_hook: ?*const fn (gpa: std.mem.Allocator, r: *std.Io.Reader, is_server: bool) anyerror!?*Packet = null;

pub fn readPacket(gpa: std.mem.Allocator, r: *std.Io.Reader, is_server: bool) anyerror!?*Packet {
    const hook = read_hook orelse return error.PacketsNotPorted;
    return hook(gpa, r, is_server);
}

pub fn writePacket(packet: *Packet, w: *std.Io.Writer) anyerror!void {
    try w.writeByte(@truncate(@as(u32, @bitCast(packet.getPacketId()))));
    try packet.vtable.writePacketData(packet, w);
}

pub fn getPacketId(self: *Packet) i32 {
    return self.vtable.getPacketId(self);
}

pub fn getPacketSize(self: *Packet) i32 {
    return self.vtable.getPacketSize(self);
}

pub fn processPacket(self: *Packet, handler: NetHandler) void {
    self.vtable.processPacket(self, handler);
}

pub fn retain(self: *Packet) void {
    _ = self.refs.fetchAdd(1, .monotonic);
}

pub fn release(self: *Packet) void {
    if (self.refs.fetchSub(1, .acq_rel) == 1) self.vtable.destroy(self);
}

pub fn writeString(text: []const u8, w: *std.Io.Writer) !void {
    if (java.string.length(text) > std.math.maxInt(i16)) return error.StringTooBig;
    try w.writeInt(i16, @intCast(java.string.length(text)), .big);
    var it: java.string.Utf16Iterator = .{ .bytes = text };
    while (it.next()) |unit| try w.writeInt(u16, unit, .big);
}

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
