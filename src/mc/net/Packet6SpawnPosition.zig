const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet6SpawnPosition = @This();

pub const Base = Packet;
pub const packet_id: i32 = 6;

base: Packet = undefined,
x_position: i32 = 0,
y_position: i32 = 0,
z_position: i32 = 0,

/// java: Packet6SpawnPosition.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet6SpawnPosition {
    return Packet.create(Packet6SpawnPosition, gpa, .{});
}

/// java: Packet6SpawnPosition.<init>(III)V
pub fn initPosition(gpa: std.mem.Allocator, x: i32, y: i32, z: i32) !*Packet6SpawnPosition {
    return Packet.create(Packet6SpawnPosition, gpa, .{ .x_position = x, .y_position = y, .z_position = z });
}

/// java: Packet6SpawnPosition.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet6SpawnPosition, r: *std.Io.Reader) !void {
    self.x_position = try r.takeInt(i32, .big);
    self.y_position = try r.takeInt(i32, .big);
    self.z_position = try r.takeInt(i32, .big);
}

/// java: Packet6SpawnPosition.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet6SpawnPosition, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.x_position, .big);
    try w.writeInt(i32, self.y_position, .big);
    try w.writeInt(i32, self.z_position, .big);
}

/// java: Packet6SpawnPosition.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet6SpawnPosition, handler: NetHandler) void {
    handler.handleSpawnPosition(self);
}

/// java: Packet6SpawnPosition.getPacketSize()I
pub fn getPacketSize(_: *Packet6SpawnPosition) i32 {
    return 12;
}
