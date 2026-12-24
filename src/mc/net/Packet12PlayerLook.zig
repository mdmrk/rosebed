const std = @import("std");

const Packet = @import("Packet.zig");
const Packet10Flying = @import("Packet10Flying.zig");

const Packet12PlayerLook = @This();

pub const Base = Packet10Flying;
pub const packet_id: i32 = 12;

base: Packet10Flying = .{},

/// java: Packet12PlayerLook.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet12PlayerLook {
    return Packet.create(Packet12PlayerLook, gpa, .{ .base = .{ .rotating = true } });
}

/// java: Packet12PlayerLook.<init>(FFZ)V
pub fn initLook(gpa: std.mem.Allocator, yaw: f32, pitch: f32, on_ground: bool) !*Packet12PlayerLook {
    return Packet.create(Packet12PlayerLook, gpa, .{ .base = .{ .yaw = yaw, .pitch = pitch, .on_ground = on_ground, .rotating = true } });
}

/// java: Packet12PlayerLook.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet12PlayerLook, r: *std.Io.Reader) !void {
    self.base.yaw = try Packet.stream.readFloat(r);
    self.base.pitch = try Packet.stream.readFloat(r);
    try self.base.readPacketData(r);
}

/// java: Packet12PlayerLook.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet12PlayerLook, w: *std.Io.Writer) !void {
    try Packet.stream.writeFloat(w, self.base.yaw);
    try Packet.stream.writeFloat(w, self.base.pitch);
    try self.base.writePacketData(w);
}

/// java: Packet12PlayerLook.getPacketSize()I
pub fn getPacketSize(_: *Packet12PlayerLook) i32 {
    return 9;
}
