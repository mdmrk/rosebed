const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet106Transaction = @This();

pub const Base = Packet;
pub const packet_id: i32 = 106;

base: Packet = undefined,
window_id: i32 = 0,
field_20028_b: i16 = 0,
field_20030_c: bool = false,

/// java: Packet106Transaction.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet106Transaction {
    return Packet.create(Packet106Transaction, gpa, .{});
}

/// java: Packet106Transaction.<init>(ISZ)V
pub fn initTransaction(gpa: std.mem.Allocator, window_id: i32, action: i16, accepted: bool) !*Packet106Transaction {
    return Packet.create(Packet106Transaction, gpa, .{ .window_id = window_id, .field_20028_b = action, .field_20030_c = accepted });
}

/// java: Packet106Transaction.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet106Transaction, r: *std.Io.Reader) !void {
    self.window_id = try r.takeInt(i8, .big);
    self.field_20028_b = try r.takeInt(i16, .big);
    self.field_20030_c = try r.takeByte() != 0;
}

/// java: Packet106Transaction.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet106Transaction, w: *std.Io.Writer) !void {
    try Packet.stream.write(w, self.window_id);
    try w.writeInt(i16, self.field_20028_b, .big);
    try w.writeByte(@intFromBool(self.field_20030_c));
}

/// java: Packet106Transaction.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet106Transaction, handler: NetHandler) void {
    handler.handleTransaction(self);
}

/// java: Packet106Transaction.getPacketSize()I
pub fn getPacketSize(_: *Packet106Transaction) i32 {
    return 4;
}
