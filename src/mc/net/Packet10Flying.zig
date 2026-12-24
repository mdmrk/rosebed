const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet10Flying = @This();

pub const Base = Packet;
pub const packet_id: i32 = 10;

base: Packet = undefined,
x_position: f64 = 0,
y_position: f64 = 0,
z_position: f64 = 0,
stance: f64 = 0,
yaw: f32 = 0,
pitch: f32 = 0,
on_ground: bool = false,
moving: bool = false,
rotating: bool = false,

/// java: Packet10Flying.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet10Flying {
    return Packet.create(Packet10Flying, gpa, .{});
}

/// java: Packet10Flying.<init>(Z)V
pub fn initOnGround(gpa: std.mem.Allocator, on_ground: bool) !*Packet10Flying {
    return Packet.create(Packet10Flying, gpa, .{ .on_ground = on_ground });
}

/// java: Packet10Flying.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet10Flying, handler: NetHandler) void {
    handler.handleFlying(self);
}

/// java: Packet10Flying.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet10Flying, r: *std.Io.Reader) !void {
    self.on_ground = try Packet.stream.read(r) != 0;
}

/// java: Packet10Flying.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet10Flying, w: *std.Io.Writer) !void {
    try Packet.stream.write(w, if (self.on_ground) 1 else 0);
}

/// java: Packet10Flying.getPacketSize()I
pub fn getPacketSize(_: *Packet10Flying) i32 {
    return 1;
}
