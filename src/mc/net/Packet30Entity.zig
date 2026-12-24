const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet30Entity = @This();

pub const Base = Packet;
pub const packet_id: i32 = 30;

base: Packet = undefined,
entity_id: i32 = 0,
x_position: i8 = 0,
y_position: i8 = 0,
z_position: i8 = 0,
yaw: i8 = 0,
pitch: i8 = 0,
rotating: bool = false,

/// java: Packet30Entity.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet30Entity {
    return Packet.create(Packet30Entity, gpa, .{});
}

/// java: Packet30Entity.<init>(I)V
pub fn initId(gpa: std.mem.Allocator, entity_id: i32) !*Packet30Entity {
    return Packet.create(Packet30Entity, gpa, .{ .entity_id = entity_id });
}

/// java: Packet30Entity.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet30Entity, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
}

/// java: Packet30Entity.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet30Entity, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
}

/// java: Packet30Entity.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet30Entity, handler: NetHandler) void {
    handler.handleEntity(self);
}

/// java: Packet30Entity.getPacketSize()I
pub fn getPacketSize(_: *Packet30Entity) i32 {
    return 4;
}
