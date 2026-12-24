const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet4UpdateTime = @This();

pub const Base = Packet;
pub const packet_id: i32 = 4;

base: Packet = undefined,
time: i64 = 0,

/// java: Packet4UpdateTime.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet4UpdateTime {
    return Packet.create(Packet4UpdateTime, gpa, .{});
}

/// java: Packet4UpdateTime.<init>(J)V
pub fn initTime(gpa: std.mem.Allocator, time: i64) !*Packet4UpdateTime {
    return Packet.create(Packet4UpdateTime, gpa, .{ .time = time });
}

/// java: Packet4UpdateTime.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet4UpdateTime, r: *std.Io.Reader) !void {
    self.time = try r.takeInt(i64, .big);
}

/// java: Packet4UpdateTime.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet4UpdateTime, w: *std.Io.Writer) !void {
    try w.writeInt(i64, self.time, .big);
}

/// java: Packet4UpdateTime.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet4UpdateTime, handler: NetHandler) void {
    handler.handleUpdateTime(self);
}

/// java: Packet4UpdateTime.getPacketSize()I
pub fn getPacketSize(_: *Packet4UpdateTime) i32 {
    return 8;
}
