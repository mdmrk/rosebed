const std = @import("std");

const Entity = @import("../entity/Entity.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet18Animation = @This();

pub const Base = Packet;
pub const packet_id: i32 = 18;

base: Packet = undefined,
entity_id: i32 = 0,
animate: i32 = 0,

/// java: Packet18Animation.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet18Animation {
    return Packet.create(Packet18Animation, gpa, .{});
}

/// java: Packet18Animation.<init>(LEntity;I)V
pub fn initAnimation(gpa: std.mem.Allocator, entity: *const Entity, animate: i32) !*Packet18Animation {
    return Packet.create(Packet18Animation, gpa, .{ .entity_id = entity.entity_id, .animate = animate });
}

/// java: Packet18Animation.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet18Animation, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
    self.animate = try r.takeInt(i8, .big);
}

/// java: Packet18Animation.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet18Animation, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
    try Packet.stream.write(w, self.animate);
}

/// java: Packet18Animation.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet18Animation, handler: NetHandler) void {
    handler.handleArmAnimation(self);
}

/// java: Packet18Animation.getPacketSize()I
pub fn getPacketSize(_: *Packet18Animation) i32 {
    return 5;
}
