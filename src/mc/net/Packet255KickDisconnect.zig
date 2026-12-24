const std = @import("std");

const java = @import("java");

const NetHandler = @import("NetHandler.zig");
const Packet = @import("Packet.zig");

const Packet255KickDisconnect = @This();

pub const Base = Packet;
pub const packet_id: i32 = 255;

base: Packet = undefined,
reason: ?[]const u8 = null,

/// java: Packet255KickDisconnect.<init>()V
pub fn init(gpa: std.mem.Allocator) !*Packet255KickDisconnect {
    return Packet.create(Packet255KickDisconnect, gpa, .{});
}

/// java: Packet255KickDisconnect.<init>(Ljava/lang/String;)V
pub fn initReason(gpa: std.mem.Allocator, reason: []const u8) !*Packet255KickDisconnect {
    const text = try gpa.dupe(u8, reason);
    errdefer gpa.free(text);
    return Packet.create(Packet255KickDisconnect, gpa, .{ .reason = text });
}

pub fn deinit(self: *Packet255KickDisconnect, gpa: std.mem.Allocator) void {
    if (self.reason) |text| gpa.free(text);
}

/// java: Packet255KickDisconnect.readPacketData(Ljava/io/DataInputStream;)V
pub fn readPacketData(self: *Packet255KickDisconnect, r: *std.Io.Reader) !void {
    const gpa = self.base.gpa;
    const text = try Packet.readString(gpa, r, 100);
    if (self.reason) |old| gpa.free(old);
    self.reason = text;
}

/// java: Packet255KickDisconnect.writePacketData(Ljava/io/DataOutputStream;)V
pub fn writePacketData(self: *Packet255KickDisconnect, w: *std.Io.Writer) !void {
    try Packet.writeString(self.reason orelse return error.NullPointer, w);
}

/// java: Packet255KickDisconnect.processPacket(LNetHandler;)V
pub fn processPacket(self: *Packet255KickDisconnect, handler: NetHandler) void {
    handler.handleKickDisconnect(self);
}

/// java: Packet255KickDisconnect.getPacketSize()I
pub fn getPacketSize(self: *Packet255KickDisconnect) i32 {
    return java.string.length(self.reason.?);
}
