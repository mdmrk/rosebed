const std = @import("std");

const Packet = @import("Packet.zig");
const Packet30Entity = @import("Packet30Entity.zig");

const Packet33RelEntityMoveLook = @This();

pub const Base = Packet30Entity;
pub const packet_id: i32 = 33;

base: Packet30Entity = .{},

/// java: Packet33RelEntityMoveLook.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet33RelEntityMoveLook {
    return Packet.create(Packet33RelEntityMoveLook, gpa, .{ .base = .{ .rotating = true } });
}

/// java: Packet33RelEntityMoveLook.<init>(IBBBBB)V
pub fn initMoveLook(gpa: std.mem.Allocator, entity_id: i32, x: i8, y: i8, z: i8, yaw: i8, pitch: i8) !*Packet33RelEntityMoveLook {
    return Packet.create(Packet33RelEntityMoveLook, gpa, .{ .base = .{ .entity_id = entity_id, .x_position = x, .y_position = y, .z_position = z, .yaw = yaw, .pitch = pitch, .rotating = true } });
}

/// java: Packet33RelEntityMoveLook.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet33RelEntityMoveLook, r: *std.Io.Reader) !void {
    try self.base.readPacketData(r);
    self.base.x_position = try r.takeInt(i8, .big);
    self.base.y_position = try r.takeInt(i8, .big);
    self.base.z_position = try r.takeInt(i8, .big);
    self.base.yaw = try r.takeInt(i8, .big);
    self.base.pitch = try r.takeInt(i8, .big);
}

/// java: Packet33RelEntityMoveLook.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet33RelEntityMoveLook, w: *std.Io.Writer) !void {
    try self.base.writePacketData(w);
    try w.writeInt(i8, self.base.x_position, .big);
    try w.writeInt(i8, self.base.y_position, .big);
    try w.writeInt(i8, self.base.z_position, .big);
    try w.writeInt(i8, self.base.yaw, .big);
    try w.writeInt(i8, self.base.pitch, .big);
}

/// java: Packet33RelEntityMoveLook.getPacketSize()I
pub fn getPacketSize(_: *Packet33RelEntityMoveLook) i32 {
    return 9;
}
