const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet200Statistic = @This();

pub const Base = Packet;
pub const packet_id: i32 = 200;

base: Packet = undefined,
field_27052_a: i32 = 0,
field_27051_b: i32 = 0,

/// java: Packet200Statistic.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet200Statistic {
    return Packet.create(Packet200Statistic, gpa, .{});
}

/// java: Packet200Statistic.<init>(II)V (server only)
pub fn initStatistic(gpa: std.mem.Allocator, stat_id: i32, amount: i32) !*Packet200Statistic {
    return Packet.create(Packet200Statistic, gpa, .{ .field_27052_a = stat_id, .field_27051_b = amount });
}

/// java: Packet200Statistic.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet200Statistic, r: *std.Io.Reader) !void {
    self.field_27052_a = try r.takeInt(i32, .big);
    self.field_27051_b = try r.takeInt(i8, .big);
}

/// java: Packet200Statistic.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet200Statistic, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.field_27052_a, .big);
    try Packet.stream.write(w, self.field_27051_b);
}

/// java: Packet200Statistic.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet200Statistic, handler: NetHandler) void {
    handler.handleStatistic(self);
}

/// java: Packet200Statistic.getPacketSize()I
pub fn getPacketSize(_: *Packet200Statistic) i32 {
    return 6;
}
