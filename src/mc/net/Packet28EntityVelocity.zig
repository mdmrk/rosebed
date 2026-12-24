const std = @import("std");

const java = @import("java");

const Entity = @import("../entity/Entity.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet28EntityVelocity = @This();

pub const Base = Packet;
pub const packet_id: i32 = 28;

base: Packet = undefined,
entity_id: i32 = 0,
motion_x: i32 = 0,
motion_y: i32 = 0,
motion_z: i32 = 0,

/// java: Packet28EntityVelocity.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet28EntityVelocity {
    return Packet.create(Packet28EntityVelocity, gpa, .{});
}

/// java: Packet28EntityVelocity.<init>(LEntity;)V
pub fn initEntity(gpa: std.mem.Allocator, entity: *const Entity) !*Packet28EntityVelocity {
    return initVelocity(gpa, entity.entity_id, entity.motion_x, entity.motion_y, entity.motion_z);
}

/// java: Packet28EntityVelocity.<init>(IDDD)V
pub fn initVelocity(gpa: std.mem.Allocator, entity_id: i32, x_in: f64, y_in: f64, z_in: f64) !*Packet28EntityVelocity {
    var x = x_in;
    var y = y_in;
    var z = z_in;
    const limit: f64 = 3.9;
    if (x < -limit) x = -limit;
    if (y < -limit) y = -limit;
    if (z < -limit) z = -limit;
    if (x > limit) x = limit;
    if (y > limit) y = limit;
    if (z > limit) z = limit;
    return Packet.create(Packet28EntityVelocity, gpa, .{
        .entity_id = entity_id,
        .motion_x = java.int.d2i(x * 8000.0),
        .motion_y = java.int.d2i(y * 8000.0),
        .motion_z = java.int.d2i(z * 8000.0),
    });
}

/// java: Packet28EntityVelocity.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet28EntityVelocity, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
    self.motion_x = try r.takeInt(i16, .big);
    self.motion_y = try r.takeInt(i16, .big);
    self.motion_z = try r.takeInt(i16, .big);
}

/// java: Packet28EntityVelocity.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet28EntityVelocity, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
    try Packet.stream.writeShort(w, self.motion_x);
    try Packet.stream.writeShort(w, self.motion_y);
    try Packet.stream.writeShort(w, self.motion_z);
}

/// java: Packet28EntityVelocity.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet28EntityVelocity, handler: NetHandler) void {
    handler.handleEntityVelocity(self);
}

/// java: Packet28EntityVelocity.getPacketSize()I
pub fn getPacketSize(_: *Packet28EntityVelocity) i32 {
    return 10;
}
