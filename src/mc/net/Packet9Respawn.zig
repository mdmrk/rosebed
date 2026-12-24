const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet9Respawn = @This();

pub const Base = Packet;
pub const packet_id: i32 = 9;

base: Packet = undefined,
dimension: i8 = 0,

/// java: Packet9Respawn.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet9Respawn {
    return Packet.create(Packet9Respawn, gpa, .{});
}

/// java: Packet9Respawn.<init>(B)V
pub fn initDimension(gpa: std.mem.Allocator, dimension: i8) !*Packet9Respawn {
    return Packet.create(Packet9Respawn, gpa, .{ .dimension = dimension });
}

/// java: Packet9Respawn.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet9Respawn, handler: NetHandler) void {
    handler.handleRespawn(self);
}

/// java: Packet9Respawn.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet9Respawn, r: *std.Io.Reader) !void {
    self.dimension = try r.takeInt(i8, .big);
}

/// java: Packet9Respawn.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet9Respawn, w: *std.Io.Writer) !void {
    try w.writeInt(i8, self.dimension, .big);
}

/// java: Packet9Respawn.getPacketSize()I
pub fn getPacketSize(_: *Packet9Respawn) i32 {
    return 1;
}
