const std = @import("std");

const Entity = @import("../entity/Entity.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet19EntityAction = @This();

pub const Base = Packet;
pub const packet_id: i32 = 19;

base: Packet = undefined,
entity_id: i32 = 0,
state: i32 = 0,

/// java: Packet19EntityAction.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet19EntityAction {
    return Packet.create(Packet19EntityAction, gpa, .{});
}

/// java: Packet19EntityAction.<init>(LEntity;I)V
pub fn initAction(gpa: std.mem.Allocator, entity: *const Entity, state: i32) !*Packet19EntityAction {
    return Packet.create(Packet19EntityAction, gpa, .{ .entity_id = entity.entity_id, .state = state });
}

/// java: Packet19EntityAction.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet19EntityAction, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
    self.state = try r.takeInt(i8, .big);
}

/// java: Packet19EntityAction.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet19EntityAction, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
    try Packet.stream.write(w, self.state);
}

/// java: Packet19EntityAction.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet19EntityAction, handler: NetHandler) void {
    handler.handleEntityAction(self);
}

/// java: Packet19EntityAction.getPacketSize()I
pub fn getPacketSize(_: *Packet19EntityAction) i32 {
    return 5;
}
