const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet50PreChunk = @This();

pub const Base = Packet;
pub const packet_id: i32 = 50;

base: Packet = undefined,
x_position: i32 = 0,
y_position: i32 = 0,
mode: bool = false,

/// java: Packet50PreChunk.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet50PreChunk {
    const self = try Packet.create(Packet50PreChunk, gpa, .{});
    self.base.is_chunk_data_packet = false;
    return self;
}

/// java: Packet50PreChunk.<init>(IIZ)V (server only)
pub fn initPreChunk(gpa: std.mem.Allocator, x: i32, z: i32, mode: bool) !*Packet50PreChunk {
    const self = try Packet.create(Packet50PreChunk, gpa, .{ .x_position = x, .y_position = z, .mode = mode });
    self.base.is_chunk_data_packet = false;
    return self;
}

/// java: Packet50PreChunk.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet50PreChunk, r: *std.Io.Reader) !void {
    self.x_position = try r.takeInt(i32, .big);
    self.y_position = try r.takeInt(i32, .big);
    self.mode = try Packet.stream.read(r) != 0;
}

/// java: Packet50PreChunk.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet50PreChunk, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.x_position, .big);
    try w.writeInt(i32, self.y_position, .big);
    try Packet.stream.write(w, if (self.mode) 1 else 0);
}

/// java: Packet50PreChunk.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet50PreChunk, handler: NetHandler) void {
    handler.handlePreChunk(self);
}

/// java: Packet50PreChunk.getPacketSize()I
pub fn getPacketSize(_: *Packet50PreChunk) i32 {
    return 9;
}
