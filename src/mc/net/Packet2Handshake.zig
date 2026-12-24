const std = @import("std");

const java = @import("java");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet2Handshake = @This();

pub const Base = Packet;
pub const packet_id: i32 = 2;

base: Packet = undefined,
username: ?[]const u8 = null,

/// java: Packet2Handshake.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet2Handshake {
    return Packet.create(Packet2Handshake, gpa, .{});
}

/// java: Packet2Handshake.<init>(Ljava/lang/String;)V
pub fn initUsername(gpa: std.mem.Allocator, username: []const u8) !*Packet2Handshake {
    const text = try gpa.dupe(u8, username);
    errdefer gpa.free(text);
    return Packet.create(Packet2Handshake, gpa, .{ .username = text });
}

pub fn deinit(self: *Packet2Handshake, gpa: std.mem.Allocator) void {
    if (self.username) |text| gpa.free(text);
}

/// java: Packet2Handshake.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet2Handshake, r: *std.Io.Reader) !void {
    const gpa = self.base.gpa;
    const text = try Packet.readString(gpa, r, 32);
    if (self.username) |old| gpa.free(old);
    self.username = text;
}

/// java: Packet2Handshake.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet2Handshake, w: *std.Io.Writer) !void {
    try Packet.writeString(self.username.?, w);
}

/// java: Packet2Handshake.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet2Handshake, handler: NetHandler) void {
    handler.handleHandshake(self);
}

/// java: Packet2Handshake.getPacketSize()I
pub fn getPacketSize(self: *Packet2Handshake) i32 {
    return 4 +% java.string.length(self.username.?) +% 4;
}
