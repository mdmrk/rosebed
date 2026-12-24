const std = @import("std");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet0KeepAlive = @This();

pub const Base = Packet;
pub const packet_id: i32 = 0;

base: Packet = undefined,

/// java: Packet0KeepAlive.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet0KeepAlive {
    return Packet.create(Packet0KeepAlive, gpa, .{});
}

/// java: Packet0KeepAlive.processPacket(LNetHandler;)V
pub fn processPacket(_: *Packet0KeepAlive, _: NetHandler) void {}

/// java: Packet0KeepAlive.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(_: *Packet0KeepAlive, _: *std.Io.Reader) !void {}

/// java: Packet0KeepAlive.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(_: *Packet0KeepAlive, _: *std.Io.Writer) !void {}

/// java: Packet0KeepAlive.getPacketSize()I
pub fn getPacketSize(_: *Packet0KeepAlive) i32 {
    return 0;
}
