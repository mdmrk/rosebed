const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet8UpdateHealth = @This();

pub const Base = Packet;
pub const packet_id: i32 = 8;

base: Packet = undefined,
health_mp: i32 = 0,

/// java: Packet8UpdateHealth.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet8UpdateHealth {
    return Packet.create(Packet8UpdateHealth, gpa, .{});
}

/// java: Packet8UpdateHealth.<init>(I)V
pub fn initHealth(gpa: std.mem.Allocator, health: i32) !*Packet8UpdateHealth {
    return Packet.create(Packet8UpdateHealth, gpa, .{ .health_mp = health });
}

/// java: Packet8UpdateHealth.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet8UpdateHealth, r: *std.Io.Reader) !void {
    self.health_mp = try r.takeInt(i16, .big);
}

/// java: Packet8UpdateHealth.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet8UpdateHealth, w: *std.Io.Writer) !void {
    try Packet.stream.writeShort(w, self.health_mp);
}

/// java: Packet8UpdateHealth.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet8UpdateHealth, handler: NetHandler) void {
    handler.handleHealth(self);
}

/// java: Packet8UpdateHealth.getPacketSize()I
pub fn getPacketSize(_: *Packet8UpdateHealth) i32 {
    return 2;
}
