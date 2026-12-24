const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet7UseEntity = @This();

pub const Base = Packet;
pub const packet_id: i32 = 7;

base: Packet = undefined,
player_entity_id: i32 = 0,
target_entity: i32 = 0,
is_left_click: i32 = 0,

/// java: Packet7UseEntity.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet7UseEntity {
    return Packet.create(Packet7UseEntity, gpa, .{});
}

/// java: Packet7UseEntity.<init>(III)V
pub fn initUse(gpa: std.mem.Allocator, player: i32, target: i32, is_left_click: i32) !*Packet7UseEntity {
    return Packet.create(Packet7UseEntity, gpa, .{ .player_entity_id = player, .target_entity = target, .is_left_click = is_left_click });
}

/// java: Packet7UseEntity.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet7UseEntity, r: *std.Io.Reader) !void {
    self.player_entity_id = try r.takeInt(i32, .big);
    self.target_entity = try r.takeInt(i32, .big);
    self.is_left_click = try r.takeInt(i8, .big);
}

/// java: Packet7UseEntity.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet7UseEntity, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.player_entity_id, .big);
    try w.writeInt(i32, self.target_entity, .big);
    try Packet.stream.write(w, self.is_left_click);
}

/// java: Packet7UseEntity.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet7UseEntity, handler: NetHandler) void {
    handler.handleUseEntity(self);
}

/// java: Packet7UseEntity.getPacketSize()I
pub fn getPacketSize(_: *Packet7UseEntity) i32 {
    return 9;
}
