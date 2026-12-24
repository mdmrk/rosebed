const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet29DestroyEntity = @This();

pub const Base = Packet;
pub const packet_id: i32 = 29;

base: Packet = undefined,
entity_id: i32 = 0,

/// java: Packet29DestroyEntity.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet29DestroyEntity {
    return Packet.create(Packet29DestroyEntity, gpa, .{});
}

/// java: Packet29DestroyEntity.<init>(I)V
pub fn initId(gpa: std.mem.Allocator, entity_id: i32) !*Packet29DestroyEntity {
    return Packet.create(Packet29DestroyEntity, gpa, .{ .entity_id = entity_id });
}

/// java: Packet29DestroyEntity.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet29DestroyEntity, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
}

/// java: Packet29DestroyEntity.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet29DestroyEntity, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
}

/// java: Packet29DestroyEntity.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet29DestroyEntity, handler: NetHandler) void {
    handler.handleDestroyEntity(self);
}

/// java: Packet29DestroyEntity.getPacketSize()I
pub fn getPacketSize(_: *Packet29DestroyEntity) i32 {
    return 4;
}
