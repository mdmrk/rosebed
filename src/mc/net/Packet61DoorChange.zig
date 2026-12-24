const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet61DoorChange = @This();

pub const Base = Packet;
pub const packet_id: i32 = 61;

base: Packet = undefined,
field_28050_a: i32 = 0,
field_28049_b: i32 = 0,
field_28053_c: i32 = 0,
field_28052_d: i32 = 0,
field_28051_e: i32 = 0,

/// java: Packet61DoorChange.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet61DoorChange {
    return Packet.create(Packet61DoorChange, gpa, .{});
}

/// java: Packet61DoorChange.<init>(IIIII)V (server only)
pub fn initEvent(gpa: std.mem.Allocator, a: i32, c: i32, d: i32, e: i32, b: i32) !*Packet61DoorChange {
    return Packet.create(Packet61DoorChange, gpa, .{
        .field_28050_a = a,
        .field_28053_c = c,
        .field_28052_d = d,
        .field_28051_e = e,
        .field_28049_b = b,
    });
}

/// java: Packet61DoorChange.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet61DoorChange, r: *std.Io.Reader) !void {
    self.field_28050_a = try r.takeInt(i32, .big);
    self.field_28053_c = try r.takeInt(i32, .big);
    self.field_28052_d = try r.takeInt(i8, .big);
    self.field_28051_e = try r.takeInt(i32, .big);
    self.field_28049_b = try r.takeInt(i32, .big);
}

/// java: Packet61DoorChange.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet61DoorChange, w: *std.Io.Writer) !void {
    try w.writeInt(i32, self.field_28050_a, .big);
    try w.writeInt(i32, self.field_28053_c, .big);
    try Packet.stream.write(w, self.field_28052_d);
    try w.writeInt(i32, self.field_28051_e, .big);
    try w.writeInt(i32, self.field_28049_b, .big);
}

/// java: Packet61DoorChange.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet61DoorChange, handler: NetHandler) void {
    handler.handleDoorChange(self);
}

/// java: Packet61DoorChange.getPacketSize()I
pub fn getPacketSize(_: *Packet61DoorChange) i32 {
    return 20;
}
