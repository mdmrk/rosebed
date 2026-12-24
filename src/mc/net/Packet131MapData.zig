const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet131MapData = @This();

pub const Base = Packet;
pub const packet_id: i32 = 131;

base: Packet = undefined,
map_id: i16 = 0,
damage: i16 = 0,
data: ?[]const u8 = null,

/// java: Packet131MapData.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet131MapData {
    const self = try Packet.create(Packet131MapData, gpa, .{});
    self.base.is_chunk_data_packet = true;
    return self;
}

/// java: Packet131MapData.<init>(SS[B)V (server only)
pub fn initMap(gpa: std.mem.Allocator, map_id: i16, damage: i16, data: []const u8) !*Packet131MapData {
    const self = try Packet.create(Packet131MapData, gpa, .{ .map_id = map_id, .damage = damage, .data = data });
    self.base.is_chunk_data_packet = true;
    return self;
}

/// `data` is owned by the packet and comes from its allocator.
pub fn deinit(self: *Packet131MapData, gpa: std.mem.Allocator) void {
    if (self.data) |data| gpa.free(data);
}

/// java: Packet131MapData.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet131MapData, r: *std.Io.Reader) !void {
    self.map_id = try r.takeInt(i16, .big);
    self.damage = try r.takeInt(i16, .big);
    const gpa = self.base.gpa;
    const data = try gpa.alloc(u8, try r.takeByte());
    @memset(data, 0);
    if (self.data) |old| gpa.free(old);
    self.data = data;
    try r.readSliceAll(data);
}

/// java: Packet131MapData.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet131MapData, w: *std.Io.Writer) !void {
    try w.writeInt(i16, self.map_id, .big);
    try w.writeInt(i16, self.damage, .big);
    const data = self.data orelse return error.NullPointer;
    try Packet.stream.write(w, @truncate(@as(i64, @intCast(data.len))));
    try w.writeAll(data);
}

/// java: Packet131MapData.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet131MapData, handler: NetHandler) void {
    handler.handleMapData(self);
}

/// java: Packet131MapData.getPacketSize()I
pub fn getPacketSize(self: *Packet131MapData) i32 {
    return 4 +% @as(i32, @intCast(self.data.?.len));
}
