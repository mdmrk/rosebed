const std = @import("std");

const Packet = @import("Packet.zig");
const Packet30Entity = @import("Packet30Entity.zig");

const Packet32EntityLook = @This();

pub const Base = Packet30Entity;
pub const packet_id: i32 = 32;

base: Packet30Entity = .{},

/// java: Packet32EntityLook.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet32EntityLook {
    return Packet.create(Packet32EntityLook, gpa, .{ .base = .{ .rotating = true } });
}

/// java: Packet32EntityLook.<init>(IBB)V
pub fn initLook(gpa: std.mem.Allocator, entity_id: i32, yaw: i8, pitch: i8) !*Packet32EntityLook {
    return Packet.create(Packet32EntityLook, gpa, .{ .base = .{ .entity_id = entity_id, .yaw = yaw, .pitch = pitch, .rotating = true } });
}

/// java: Packet32EntityLook.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet32EntityLook, r: *std.Io.Reader) !void {
    try self.base.readPacketData(r);
    self.base.yaw = try r.takeInt(i8, .big);
    self.base.pitch = try r.takeInt(i8, .big);
}

/// java: Packet32EntityLook.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet32EntityLook, w: *std.Io.Writer) !void {
    try self.base.writePacketData(w);
    try w.writeInt(i8, self.base.yaw, .big);
    try w.writeInt(i8, self.base.pitch, .big);
}

/// java: Packet32EntityLook.getPacketSize()I
pub fn getPacketSize(_: *Packet32EntityLook) i32 {
    return 6;
}
