const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet22Collect = @This();

pub const Base = Packet;
pub const packet_id: i32 = 22;

base: Packet = undefined,
collected_entity_id: i32 = 0,
collector_entity_id: i32 = 0,

/// java: Packet22Collect.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet22Collect {
    return Packet.create(Packet22Collect, gpa, .{});
}

/// java: Packet22Collect.<init>(II)V
pub fn initCollect(gpa: std.mem.Allocator, collected_entity_id: i32, collector_entity_id: i32) !*Packet22Collect {
    return Packet.create(Packet22Collect, gpa, .{ .collected_entity_id = collected_entity_id, .collector_entity_id = collector_entity_id });
}

/// java: Packet22Collect.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet22Collect, r: *std.Io.Reader) !void {
    self.collected_entity_id = try r.takeInt(i32, .big);
    self.collector_entity_id = try r.takeInt(i32, .big);
}

/// java: Packet22Collect.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet22Collect, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.collected_entity_id, .big);
    try w.writeInt(i32, self.collector_entity_id, .big);
}

/// java: Packet22Collect.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet22Collect, handler: NetHandler) void {
    handler.handleCollect(self);
}

/// java: Packet22Collect.getPacketSize()I
pub fn getPacketSize(_: *Packet22Collect) i32 {
    return 8;
}
