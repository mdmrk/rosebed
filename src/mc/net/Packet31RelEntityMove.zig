const std = @import("std");

const Packet = @import("Packet.zig");
const Packet30Entity = @import("Packet30Entity.zig");

const Packet31RelEntityMove = @This();

pub const Base = Packet30Entity;
pub const packet_id: i32 = 31;

base: Packet30Entity = .{},

/// java: Packet31RelEntityMove.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet31RelEntityMove {
    return Packet.create(Packet31RelEntityMove, gpa, .{});
}

/// java: Packet31RelEntityMove.<init>(IBBB)V
pub fn initMove(gpa: std.mem.Allocator, entity_id: i32, x: i8, y: i8, z: i8) !*Packet31RelEntityMove {
    return Packet.create(Packet31RelEntityMove, gpa, .{ .base = .{ .entity_id = entity_id, .x_position = x, .y_position = y, .z_position = z } });
}

/// java: Packet31RelEntityMove.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet31RelEntityMove, r: *std.Io.Reader) !void {
    try self.base.readPacketData(r);
    self.base.x_position = try r.takeInt(i8, .big);
    self.base.y_position = try r.takeInt(i8, .big);
    self.base.z_position = try r.takeInt(i8, .big);
}

/// java: Packet31RelEntityMove.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet31RelEntityMove, w: *std.Io.Writer) !void {
    try self.base.writePacketData(w);
    try w.writeInt(i8, self.base.x_position, .big);
    try w.writeInt(i8, self.base.y_position, .big);
    try w.writeInt(i8, self.base.z_position, .big);
}

/// java: Packet31RelEntityMove.getPacketSize()I
pub fn getPacketSize(_: *Packet31RelEntityMove) i32 {
    return 7;
}
