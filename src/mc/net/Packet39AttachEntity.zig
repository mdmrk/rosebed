const std = @import("std");

const Entity = @import("../entity/Entity.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet39AttachEntity = @This();

pub const Base = Packet;
pub const packet_id: i32 = 39;

base: Packet = undefined,
entity_id: i32 = 0,
vehicle_entity_id: i32 = 0,

/// java: Packet39AttachEntity.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet39AttachEntity {
    return Packet.create(Packet39AttachEntity, gpa, .{});
}

/// java: Packet39AttachEntity.<init>(LEntity;LEntity;)V
pub fn initAttach(gpa: std.mem.Allocator, entity: *const Entity, vehicle: ?*const Entity) !*Packet39AttachEntity {
    return Packet.create(Packet39AttachEntity, gpa, .{ .entity_id = entity.entity_id, .vehicle_entity_id = if (vehicle) |v| v.entity_id else -1 });
}

/// java: Packet39AttachEntity.getPacketSize()I
pub fn getPacketSize(_: *Packet39AttachEntity) i32 {
    return 8;
}

/// java: Packet39AttachEntity.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet39AttachEntity, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
    self.vehicle_entity_id = try r.takeInt(i32, .big);
}

/// java: Packet39AttachEntity.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet39AttachEntity, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
    try w.writeInt(i32, self.vehicle_entity_id, .big);
}

/// java: Packet39AttachEntity.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet39AttachEntity, handler: NetHandler) void {
    handler.handleAttachEntity(self);
}
