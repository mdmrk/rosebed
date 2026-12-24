const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet16BlockItemSwitch = @This();

pub const Base = Packet;
pub const packet_id: i32 = 16;

base: Packet = undefined,
id: i32 = 0,

/// java: Packet16BlockItemSwitch.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet16BlockItemSwitch {
    return Packet.create(Packet16BlockItemSwitch, gpa, .{});
}

/// java: Packet16BlockItemSwitch.<init>(I)V
pub fn initId(gpa: std.mem.Allocator, id: i32) !*Packet16BlockItemSwitch {
    return Packet.create(Packet16BlockItemSwitch, gpa, .{ .id = id });
}

/// java: Packet16BlockItemSwitch.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet16BlockItemSwitch, r: *std.Io.Reader) !void {
    self.id = try r.takeInt(i16, .big);
}

/// java: Packet16BlockItemSwitch.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet16BlockItemSwitch, w: *std.Io.Writer) !void {
    try Packet.stream.writeShort(w, self.id);
}

/// java: Packet16BlockItemSwitch.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet16BlockItemSwitch, handler: NetHandler) void {
    handler.handleBlockItemSwitch(self);
}

/// java: Packet16BlockItemSwitch.getPacketSize()I
pub fn getPacketSize(_: *Packet16BlockItemSwitch) i32 {
    return 2;
}
