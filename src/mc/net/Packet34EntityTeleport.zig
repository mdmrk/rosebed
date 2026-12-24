const std = @import("std");

const java = @import("java");

const Entity = @import("../entity/Entity.zig");
const MathHelper = @import("../util/MathHelper.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet34EntityTeleport = @This();

pub const Base = Packet;
pub const packet_id: i32 = 34;

base: Packet = undefined,
entity_id: i32 = 0,
x_position: i32 = 0,
y_position: i32 = 0,
z_position: i32 = 0,
yaw: i8 = 0,
pitch: i8 = 0,

/// java: Packet34EntityTeleport.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet34EntityTeleport {
    return Packet.create(Packet34EntityTeleport, gpa, .{});
}

/// java: Packet34EntityTeleport.<init>(LEntity;)V
pub fn initEntity(gpa: std.mem.Allocator, entity: *const Entity) !*Packet34EntityTeleport {
    var value: Packet34EntityTeleport = .{ .entity_id = entity.entity_id };
    value.x_position = MathHelper.floorDouble(entity.pos_x * 32.0);
    value.y_position = MathHelper.floorDouble(entity.pos_y * 32.0);
    value.z_position = MathHelper.floorDouble(entity.pos_z * 32.0);
    value.yaw = java.int.i2b(java.int.f2i(entity.rotation_yaw * 256.0 / 360.0));
    value.pitch = java.int.i2b(java.int.f2i(entity.rotation_pitch * 256.0 / 360.0));
    return Packet.create(Packet34EntityTeleport, gpa, value);
}

/// java: Packet34EntityTeleport.<init>(IIIIBB)V
pub fn initPosition(gpa: std.mem.Allocator, entity_id: i32, x: i32, y: i32, z: i32, yaw: i8, pitch: i8) !*Packet34EntityTeleport {
    return Packet.create(Packet34EntityTeleport, gpa, .{ .entity_id = entity_id, .x_position = x, .y_position = y, .z_position = z, .yaw = yaw, .pitch = pitch });
}

/// java: Packet34EntityTeleport.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet34EntityTeleport, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
    self.x_position = try r.takeInt(i32, .big);
    self.y_position = try r.takeInt(i32, .big);
    self.z_position = try r.takeInt(i32, .big);
    self.yaw = java.int.i2b(try Packet.stream.read(r));
    self.pitch = java.int.i2b(try Packet.stream.read(r));
}

/// java: Packet34EntityTeleport.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet34EntityTeleport, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
    try w.writeInt(i32, self.x_position, .big);
    try w.writeInt(i32, self.y_position, .big);
    try w.writeInt(i32, self.z_position, .big);
    try Packet.stream.write(w, self.yaw);
    try Packet.stream.write(w, self.pitch);
}

/// java: Packet34EntityTeleport.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet34EntityTeleport, handler: NetHandler) void {
    handler.handleEntityTeleport(self);
}

/// java: Packet34EntityTeleport.getPacketSize()I
pub fn getPacketSize(_: *Packet34EntityTeleport) i32 {
    return 34;
}
