const std = @import("std");

const Packet = @import("Packet.zig");
const Packet10Flying = @import("Packet10Flying.zig");

const Packet13PlayerLookMove = @This();

pub const Base = Packet10Flying;
pub const packet_id: i32 = 13;

base: Packet10Flying = .{},

/// java: Packet13PlayerLookMove.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet13PlayerLookMove {
    return Packet.create(Packet13PlayerLookMove, gpa, .{ .base = .{ .rotating = true, .moving = true } });
}

/// java: Packet13PlayerLookMove.<init>(DDDDFFZ)V
pub fn initPositionLook(gpa: std.mem.Allocator, x: f64, y: f64, stance: f64, z: f64, yaw: f32, pitch: f32, on_ground: bool) !*Packet13PlayerLookMove {
    return Packet.create(Packet13PlayerLookMove, gpa, .{ .base = .{
        .x_position = x,
        .y_position = y,
        .stance = stance,
        .z_position = z,
        .yaw = yaw,
        .pitch = pitch,
        .on_ground = on_ground,
        .rotating = true,
        .moving = true,
    } });
}

/// java: Packet13PlayerLookMove.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet13PlayerLookMove, r: *std.Io.Reader) !void {
    self.base.x_position = try Packet.stream.readDouble(r);
    self.base.y_position = try Packet.stream.readDouble(r);
    self.base.stance = try Packet.stream.readDouble(r);
    self.base.z_position = try Packet.stream.readDouble(r);
    self.base.yaw = try Packet.stream.readFloat(r);
    self.base.pitch = try Packet.stream.readFloat(r);
    try self.base.readPacketData(r);
}

/// java: Packet13PlayerLookMove.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet13PlayerLookMove, w: *std.Io.Writer) !void {
    try Packet.stream.writeDouble(w, self.base.x_position);
    try Packet.stream.writeDouble(w, self.base.y_position);
    try Packet.stream.writeDouble(w, self.base.stance);
    try Packet.stream.writeDouble(w, self.base.z_position);
    try Packet.stream.writeFloat(w, self.base.yaw);
    try Packet.stream.writeFloat(w, self.base.pitch);
    try self.base.writePacketData(w);
}

/// java: Packet13PlayerLookMove.getPacketSize()I
pub fn getPacketSize(_: *Packet13PlayerLookMove) i32 {
    return 41;
}
