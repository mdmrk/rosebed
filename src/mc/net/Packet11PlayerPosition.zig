const std = @import("std");

const Packet = @import("Packet.zig");
const Packet10Flying = @import("Packet10Flying.zig");

const Packet11PlayerPosition = @This();

pub const Base = Packet10Flying;
pub const packet_id: i32 = 11;

base: Packet10Flying = .{},

/// java: Packet11PlayerPosition.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet11PlayerPosition {
    return Packet.create(Packet11PlayerPosition, gpa, .{ .base = .{ .moving = true } });
}

/// java: Packet11PlayerPosition.<init>(DDDDZ)V
pub fn initPosition(gpa: std.mem.Allocator, x: f64, y: f64, stance: f64, z: f64, on_ground: bool) !*Packet11PlayerPosition {
    return Packet.create(Packet11PlayerPosition, gpa, .{ .base = .{
        .x_position = x,
        .y_position = y,
        .stance = stance,
        .z_position = z,
        .on_ground = on_ground,
        .moving = true,
    } });
}

/// java: Packet11PlayerPosition.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet11PlayerPosition, r: *std.Io.Reader) !void {
    self.base.x_position = try Packet.stream.readDouble(r);
    self.base.y_position = try Packet.stream.readDouble(r);
    self.base.stance = try Packet.stream.readDouble(r);
    self.base.z_position = try Packet.stream.readDouble(r);
    try self.base.readPacketData(r);
}

/// java: Packet11PlayerPosition.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet11PlayerPosition, w: *std.Io.Writer) !void {
    try Packet.stream.writeDouble(w, self.base.x_position);
    try Packet.stream.writeDouble(w, self.base.y_position);
    try Packet.stream.writeDouble(w, self.base.stance);
    try Packet.stream.writeDouble(w, self.base.z_position);
    try self.base.writePacketData(w);
}

/// java: Packet11PlayerPosition.getPacketSize()I
pub fn getPacketSize(_: *Packet11PlayerPosition) i32 {
    return 33;
}
