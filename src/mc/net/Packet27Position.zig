const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet27Position = @This();

pub const Base = Packet;
pub const packet_id: i32 = 27;

base: Packet = undefined,
strafe_movement: f32 = 0, // client name: field_22039_a
foward_movement: f32 = 0, // client name: field_22038_b
field_22043_c: bool = false, // server name: field_22039_c
is_in_jump: bool = false, // client name: field_22042_d
pitch_rotation: f32 = 0, // client name: field_22041_e
yaw_rotation: f32 = 0, // client name: field_22040_f

/// java: Packet27Position.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet27Position {
    return Packet.create(Packet27Position, gpa, .{});
}

/// java: Packet27Position.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet27Position, r: *std.Io.Reader) !void {
    self.strafe_movement = try Packet.stream.readFloat(r);
    self.foward_movement = try Packet.stream.readFloat(r);
    self.pitch_rotation = try Packet.stream.readFloat(r);
    self.yaw_rotation = try Packet.stream.readFloat(r);
    self.field_22043_c = try r.takeByte() != 0;
    self.is_in_jump = try r.takeByte() != 0;
}

/// java: Packet27Position.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet27Position, w: *std.Io.Writer) !void {
    try Packet.stream.writeFloat(w, self.strafe_movement);
    try Packet.stream.writeFloat(w, self.foward_movement);
    try Packet.stream.writeFloat(w, self.pitch_rotation);
    try Packet.stream.writeFloat(w, self.yaw_rotation);
    try w.writeByte(@intFromBool(self.field_22043_c));
    try w.writeByte(@intFromBool(self.is_in_jump));
}

/// java: Packet27Position.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet27Position, handler: NetHandler) void {
    handler.handlePosition(self);
}

/// java: Packet27Position.getPacketSize()I
pub fn getPacketSize(_: *Packet27Position) i32 {
    return 18;
}

/// java: Packet27Position.func_22031_c()F
pub fn func_22031_c(self: *const Packet27Position) f32 {
    return self.strafe_movement;
}

/// java: Packet27Position.func_22029_d()F
pub fn func_22029_d(self: *const Packet27Position) f32 {
    return self.pitch_rotation;
}

/// java: Packet27Position.func_22028_e()F
pub fn func_22028_e(self: *const Packet27Position) f32 {
    return self.foward_movement;
}

/// java: Packet27Position.func_22033_f()F
pub fn func_22033_f(self: *const Packet27Position) f32 {
    return self.yaw_rotation;
}

/// java: Packet27Position.func_22032_g()Z
pub fn func_22032_g(self: *const Packet27Position) bool {
    return self.field_22043_c;
}

/// java: Packet27Position.func_22030_h()Z
pub fn func_22030_h(self: *const Packet27Position) bool {
    return self.is_in_jump;
}
