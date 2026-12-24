const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet38EntityStatus = @This();

pub const Base = Packet;
pub const packet_id: i32 = 38;

base: Packet = undefined,
entity_id: i32 = 0,
entity_status: i8 = 0,

/// java: Packet38EntityStatus.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet38EntityStatus {
    return Packet.create(Packet38EntityStatus, gpa, .{});
}

/// java: Packet38EntityStatus.<init>(IB)V
pub fn initStatus(gpa: std.mem.Allocator, entity_id: i32, status: i8) !*Packet38EntityStatus {
    return Packet.create(Packet38EntityStatus, gpa, .{ .entity_id = entity_id, .entity_status = status });
}

/// java: Packet38EntityStatus.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet38EntityStatus, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
    self.entity_status = try r.takeInt(i8, .big);
}

/// java: Packet38EntityStatus.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet38EntityStatus, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
    try w.writeInt(i8, self.entity_status, .big);
}

/// java: Packet38EntityStatus.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet38EntityStatus, handler: NetHandler) void {
    handler.handleEntityStatus(self);
}

/// java: Packet38EntityStatus.getPacketSize()I
pub fn getPacketSize(_: *Packet38EntityStatus) i32 {
    return 5;
}
