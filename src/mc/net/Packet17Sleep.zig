const std = @import("std");

const Entity = @import("../entity/Entity.zig");
const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet17Sleep = @This();

pub const Base = Packet;
pub const packet_id: i32 = 17;

base: Packet = undefined,
entity_id: i32 = 0,
x: i32 = 0,
y: i32 = 0,
z: i32 = 0,
sleep_type: i32 = 0,

/// java: Packet17Sleep.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet17Sleep {
    return Packet.create(Packet17Sleep, gpa, .{});
}

/// java: Packet17Sleep.<init>(LEntity;IIII)V
pub fn initSleep(gpa: std.mem.Allocator, entity: *const Entity, sleep_type: i32, x: i32, y: i32, z: i32) !*Packet17Sleep {
    return Packet.create(Packet17Sleep, gpa, .{ .sleep_type = sleep_type, .x = x, .y = y, .z = z, .entity_id = entity.entity_id });
}

/// java: Packet17Sleep.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet17Sleep, r: *std.Io.Reader) !void {
    self.entity_id = try r.takeInt(i32, .big);
    self.sleep_type = try r.takeInt(i8, .big);
    self.x = try r.takeInt(i32, .big);
    self.y = try r.takeInt(i8, .big);
    self.z = try r.takeInt(i32, .big);
}

/// java: Packet17Sleep.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet17Sleep, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.entity_id, .big);
    try Packet.stream.write(w, self.sleep_type);
    try w.writeInt(i32, self.x, .big);
    try Packet.stream.write(w, self.y);
    try w.writeInt(i32, self.z, .big);
}

/// java: Packet17Sleep.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet17Sleep, handler: NetHandler) void {
    handler.handleSleep(self);
}

/// java: Packet17Sleep.getPacketSize()I
pub fn getPacketSize(_: *Packet17Sleep) i32 {
    return 14;
}
