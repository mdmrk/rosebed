const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet14BlockDig = @This();

pub const Base = Packet;
pub const packet_id: i32 = 14;

base: Packet = undefined,
x_position: i32 = 0,
y_position: i32 = 0,
z_position: i32 = 0,
face: i32 = 0,
status: i32 = 0,

/// java: Packet14BlockDig.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet14BlockDig {
    return Packet.create(Packet14BlockDig, gpa, .{});
}

/// java: Packet14BlockDig.<init>(IIIII)V
pub fn initDig(gpa: std.mem.Allocator, status: i32, x: i32, y: i32, z: i32, face: i32) !*Packet14BlockDig {
    return Packet.create(Packet14BlockDig, gpa, .{ .status = status, .x_position = x, .y_position = y, .z_position = z, .face = face });
}

/// java: Packet14BlockDig.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet14BlockDig, r: *std.Io.Reader) !void {
    self.status = try Packet.stream.read(r);
    self.x_position = try r.takeInt(i32, .big);
    self.y_position = try Packet.stream.read(r);
    self.z_position = try r.takeInt(i32, .big);
    self.face = try Packet.stream.read(r);
}

/// java: Packet14BlockDig.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet14BlockDig, w: *std.Io.Writer) !void {
    try Packet.stream.write(w, self.status);
    try w.writeInt(i32, self.x_position, .big);
    try Packet.stream.write(w, self.y_position);
    try w.writeInt(i32, self.z_position, .big);
    try Packet.stream.write(w, self.face);
}

/// java: Packet14BlockDig.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet14BlockDig, handler: NetHandler) void {
    handler.handleBlockDig(self);
}

/// java: Packet14BlockDig.getPacketSize()I
pub fn getPacketSize(_: *Packet14BlockDig) i32 {
    return 11;
}
